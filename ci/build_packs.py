"""Build the g3e resource packs + index.json from library/ (CI and local).

Usage: python ci/build_packs.py --godot <godot binary> --out dist [--platforms android,desktop] [--tag packs-latest]

For every library/g3e/<source>/catalog.json and platform: an export preset that exports only res://g3e/<source>/
(scenes, resources, scripts, shaders + their dependencies + the catalogue), then `--export-pack`.
index.json (format g3e.index/1) lists each source's packs (file, size, sha256) per platform, the kinds table and the
minimum client version. File names in it are relative to index.json, so the client fetches them next to it.
"""
import argparse
import datetime
import hashlib
import json
import os
import subprocess
import sys

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
LIB = os.path.join(ROOT, "library")
FORMAT = "g3e.index/1"
MIN_CLIENT = 1  # raise when a pack needs a newer client (driver / stage API)
PLATFORMS = {
    # platform -> Godot export platform (decides the texture formats in the pack)
    "android": "Android",
    "desktop": "Linux",
}
OPTION = {"Android": "gradle_build/use_gradle_build=false", "Linux": "binary_format/embed_pck=false"}  # a section needs a key
RESOURCE_EXT = (".tscn", ".tres", ".gd", ".gdshader", ".gdshaderinc", ".res", ".scn")


def sources():
    g3e = os.path.join(LIB, "g3e")
    return sorted(s for s in os.listdir(g3e) if os.path.exists(os.path.join(g3e, s, "catalog.json")))


def preset_cfg(presets):
    out = []
    for i, (name, platform, files, include) in enumerate(presets):
        listed = ", ".join(f'"res://{f}"' for f in files)
        out.append(f"""[preset.{i}]

name="{name}"
platform="{platform}"
runnable=false
dedicated_server=false
custom_features=""
export_filter="resources"
export_files=PackedStringArray({listed})
include_filter="{include}"
exclude_filter=""
export_path=""

[preset.{i}.options]

{OPTION[platform]}
""")
    return "".join(out)


def sha256(p):
    h = hashlib.sha256()
    with open(p, "rb") as f:
        for b in iter(lambda: f.read(1 << 20), b""):
            h.update(b)
    return h.hexdigest()


def godot(binary, *args):
    cmd = [binary, "--headless", "--path", LIB, *args]
    print("+", " ".join(cmd), flush=True)
    p = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace")
    log = p.stdout + p.stderr
    if p.returncode != 0:
        print(log[-4000:])
        raise SystemExit(f"godot failed ({p.returncode})")
    return log


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--godot", required=True)
    ap.add_argument("--out", default=os.path.join(ROOT, "dist"))
    ap.add_argument("--platforms", default="android,desktop")
    ap.add_argument("--tag", default="")
    a = ap.parse_args()
    plats = [p for p in a.platforms.split(",") if p]
    a.out = os.path.abspath(a.out)  # godot runs with --path library
    os.makedirs(a.out, exist_ok=True)
    srcs = sources()
    presets = []
    for s in srcs:
        files = []
        for dp, dn, fn in os.walk(os.path.join(LIB, "g3e", s)):
            for f in fn:
                if f.endswith(RESOURCE_EXT):
                    files.append(os.path.relpath(os.path.join(dp, f), LIB).replace(os.sep, "/"))
        for p in plats:
            presets.append((f"{s}-{p}", PLATFORMS[p], sorted(files), f"g3e/{s}/catalog.json"))
    with open(os.path.join(LIB, "export_presets.cfg"), "w", encoding="utf-8", newline="\n") as f:
        f.write(preset_cfg(presets))
    godot(a.godot, "--import")
    index = {"format": FORMAT, "min_client": MIN_CLIENT, "tag": a.tag,
             "built": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
             "commit": os.environ.get("GITHUB_SHA", ""),
             "kinds": json.load(open(os.path.join(ROOT, "kinds.json"), encoding="utf-8"))["kinds"],
             "sources": []}
    for s in srcs:
        cat = json.load(open(os.path.join(LIB, "g3e", s, "catalog.json"), encoding="utf-8"))
        entry = {"id": s, "effects": len(cat["effects"]), "catalog": f"res://g3e/{s}/catalog.json", "packs": {}}
        for p in plats:
            name = f"g3e-{s}-{p}.pck"
            out = os.path.join(a.out, name)
            if os.path.exists(out):
                os.remove(out)
            godot(a.godot, "--export-pack", f"{s}-{p}", out)
            if not os.path.exists(out):
                raise SystemExit(f"no pack written: {out}")
            entry["packs"][p] = {"file": name, "size": os.path.getsize(out), "sha256": sha256(out)}
            print(f"{name}: {os.path.getsize(out) / 1e6:.1f} MB")
        index["sources"].append(entry)
    with open(os.path.join(a.out, "index.json"), "w", encoding="utf-8", newline="\n") as f:
        json.dump(index, f, indent=1)
    print(f"index.json: {len(srcs)} source(s), platforms {plats}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
