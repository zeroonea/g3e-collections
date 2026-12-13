#!/usr/bin/env python3
"""Build g3e-client's slim Android export template: Godot compiled without what the client never uses.

The stock Android template is the whole engine (Vulkan renderer, XR, navigation, 2D physics, video, networking
modules ...) for every CPU type: two of them made the first APK 52 MB. `g3e_android.gdbuild` (a Godot build profile,
from GOE's slim engine; it KEEPS the noise module: the effects use NoiseTexture2D / FastNoiseLite) switches those
parts off. Per CPU type (`--arch arm64` for phones, `--arch x86_64` for emulators) this script

  1. checks out Godot <version>-stable into <work>/src (shallow, once),
  2. makes sure the NDK that Godot version asks for is installed (sdkmanager, ANDROID_HOME),
  3. compiles the release library with SCons + the profile (optimize=size, fat LTO),
  4. writes <work>/android_release_<arch>.apk = the stock template with that library swapped in and the other CPU
     types' libraries left out; the Android preset uses it as its custom release template.

`--key` prints `engine-<version>-<hash>-<arch>`: CI keeps each build as the GitHub release of that name and only
compiles when it is missing (the hash covers the version, SCons options, profile and FORMAT).

  python ci/engine/build.py --arch arm64 [--version 4.7.2] [--work build/engine] [--jobs N]
  python ci/engine/build.py --arch arm64 --key
"""

import argparse
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import zipfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[1]
PROFILE = HERE / "g3e_android.gdbuild"
ABI = {"arm64": "arm64-v8a", "x86_64": "x86_64"}
FORMAT = 1
# `production` would turn Swappy (frame pacing) on, which only Vulkan uses: the profile drops Vulkan.
SCONS_ARGS = ["platform=android", "target=template_release", "production=yes", "lto=full", "swappy=no",
              "optimize=size"]


def stock_template(version: str) -> Path:
    name = f"{version}.stable"
    if sys.platform.startswith("win"):
        base = Path(os.environ["APPDATA"]) / "Godot" / "export_templates"
    elif sys.platform == "darwin":
        base = Path.home() / "Library" / "Application Support" / "Godot" / "export_templates"
    else:
        base = Path(os.environ.get("XDG_DATA_HOME", Path.home() / ".local" / "share")) / "godot" / "export_templates"
    return base / name / "android_release.apk"


def stamp_of(version: str, arch: str) -> str:
    h = hashlib.sha256()
    h.update(f"{version}/{FORMAT}/{arch}".encode())
    h.update(json.dumps(SCONS_ARGS).encode())
    h.update(PROFILE.read_bytes().replace(b"\r\n", b"\n"))
    return h.hexdigest()


def run(cmd: list, cwd: Path, env=None) -> None:
    print("+", " ".join(str(c) for c in cmd), flush=True)
    subprocess.run(cmd, cwd=cwd, env=env, check=True)


def checkout(src: Path, version: str) -> None:
    tag = f"{version}-stable"
    if (src / "SConstruct").exists():
        have = subprocess.run(["git", "describe", "--tags", "--exact-match"], cwd=src, capture_output=True, text=True)
        if have.stdout.strip() == tag:
            return
        shutil.rmtree(src)
    src.parent.mkdir(parents=True, exist_ok=True)
    run(["git", "clone", "--depth", "1", "--branch", tag, "https://github.com/godotengine/godot.git", str(src)], src.parent)


def ensure_ndk(src: Path, env: dict) -> None:
    """Install the NDK version platform/android/detect.py asks for, when the SDK lacks it."""
    detect = (src / "platform/android/detect.py").read_text(encoding="utf-8")
    m = re.search(r'def get_ndk_version\(\)[^:]*:\s*return\s+"([^"]+)"', detect)
    if not m:
        print("NDK version not found in detect.py: leaving it to SCons")
        return
    ndk = m.group(1)
    home = Path(env["ANDROID_HOME"])
    if (home / "ndk" / ndk).exists():
        print(f"NDK {ndk}: present")
        return
    sdkm = None
    for c in ["cmdline-tools/latest/bin/sdkmanager", "cmdline-tools/bin/sdkmanager"]:
        if (home / c).exists():
            sdkm = home / c
            break
    if sdkm is None:
        sys.exit(f"NDK {ndk} missing and no sdkmanager under {home}")
    print(f"NDK {ndk}: installing", flush=True)
    subprocess.run([str(sdkm), "--install", f"ndk;{ndk}"], input="y\n" * 10, text=True, check=True, env=env)


def compile_lib(src: Path, arch: str, jobs: int) -> Path:
    env = dict(os.environ)
    env["ANDROID_HOME"] = env.get("ANDROID_HOME") or env.get("ANDROID_SDK_ROOT", "")
    if not env["ANDROID_HOME"]:
        sys.exit("ANDROID_HOME is not set (the Android SDK)")
    ensure_ndk(src, env)
    run([sys.executable, "-m", "SCons", *SCONS_ARGS, f"arch={arch}", f"build_profile={PROFILE}", f"-j{jobs}"], src, env)
    lib = src / f"platform/android/java/lib/libs/release/{ABI[arch]}/libgodot_android.so"
    if not lib.exists():
        sys.exit(f"build finished but {lib} is missing")
    return lib


def swap_lib(stock: Path, lib: Path, arch: str, out: Path) -> None:
    """The stock template, entry for entry, with this CPU type's engine library replaced and the others dropped."""
    keep = f"lib/{ABI[arch]}/"
    target = keep + "libgodot_android.so"
    tmp = out.with_suffix(".tmp")
    data = lib.read_bytes()
    with zipfile.ZipFile(stock) as zin, zipfile.ZipFile(tmp, "w") as zout:
        if target not in zin.namelist():
            sys.exit(f"{stock} has no {target}")
        for info in zin.infolist():
            if info.filename.startswith("lib/") and not info.filename.startswith(keep):
                continue
            body = data if info.filename == target else zin.read(info)
            zout.writestr(info, body, compress_type=info.compress_type)
    tmp.replace(out)


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--arch", choices=sorted(ABI), required=True)
    ap.add_argument("--version", default=os.environ.get("GODOT_VERSION", "4.7.2"))
    ap.add_argument("--work", type=Path, default=REPO / "build" / "engine")
    ap.add_argument("--jobs", type=int, default=os.cpu_count() or 2)
    ap.add_argument("--stock", type=Path, help="stock android_release.apk (default: the installed templates)")
    ap.add_argument("--key", action="store_true", help="print the build's key and exit")
    a = ap.parse_args()
    if a.key:
        print(f"engine-{a.version}-{stamp_of(a.version, a.arch)[:12]}-{a.arch}")
        return
    work = a.work.resolve()
    out = work / f"android_release_{a.arch}.apk"
    stock = a.stock or stock_template(a.version)
    if not stock.exists():
        sys.exit(f"stock template not found: {stock} (install the Godot {a.version} export templates)")
    src = work / "src"
    checkout(src, a.version)
    lib = compile_lib(src, a.arch, a.jobs)
    swap_lib(stock, lib, a.arch, out)
    mb = 1024 * 1024
    with zipfile.ZipFile(out) as z:
        info = z.getinfo(f"lib/{ABI[a.arch]}/libgodot_android.so")
    print(f"engine library ({a.arch}): {info.file_size / mb:.1f} MB ({info.compress_size / mb:.1f} MB compressed)")
    print(f"wrote {out}")


if __name__ == "__main__":
    main()
