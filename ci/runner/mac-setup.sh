#!/usr/bin/env bash
# g3e CI: the macOS runner on the Mac mini (same setup as GOE's tools/ci-runner/mac-setup.sh, its own runner folder).
#   bash ci/runner/mac-setup.sh                                        # tools, Android SDK / NDK, Godot, runner files
#   bash ci/runner/mac-setup.sh register zeroonea/g3e-collections      # register g3e-mac-1 (token from gh) + LaunchAgent
#   bash ci/runner/mac-setup.sh register zeroonea/g3e-collections <<< "$TOKEN"   # same, with a registration token
# The workflows run on it when the repo variable G3E_RUNNER is `g3e-macos` (unset = GitHub's ubuntu-24.04).
set -euo pipefail
GODOT_VERSION="${GODOT_VERSION:-4.7.2}"
NDK="29.0.14206865"            # Godot 4.7.2's platform/android/detect.py get_ndk_version()
BUILD_TOOLS="36.1.0"
RUNNER="$HOME/g3e-actions-runner"
SDK="$HOME/Library/Android/sdk"

if [ "${1:-}" = register ]; then
  repo="$2"
  # token on stdin (`... register OWNER/REPO <<< "$TOKEN"`), else from this Mac's gh login
  if [ ! -t 0 ]; then read -r tok || true; fi
  [ -n "${tok:-}" ] || tok=$(gh api -X POST "repos/$repo/actions/runners/registration-token" -q .token)
  [ -n "$tok" ] || { echo "no registration token"; exit 1; }
  cd "$RUNNER"
  if [ -f .runner ]; then { ./svc.sh stop; ./svc.sh uninstall; } >/dev/null 2>&1 || true; rm -f .runner .credentials .credentials_rsaparams .service; fi
  ./config.sh --unattended --replace --url "https://github.com/$repo" --token "$tok" --name g3e-mac-1 \
    --labels g3e-macos --work _work >/dev/null
  ./svc.sh install >/dev/null && ./svc.sh start >/dev/null && ./svc.sh status | grep -iE 'started|running|status' | head -2
  exit 0
fi

command -v brew >/dev/null || { echo "Homebrew missing: https://brew.sh"; exit 1; }
brew list gh >/dev/null 2>&1 || brew install gh
brew list openjdk@17 >/dev/null 2>&1 || brew install openjdk@17
JAVA_HOME="$(brew --prefix openjdk@17)/libexec/openjdk.jdk/Contents/Home"
# Apple's python3 (3.9, old pip) rejects --break-system-packages; brew's python needs it
python3 -m SCons --version >/dev/null 2>&1 || python3 -m pip install --user scons   || python3 -m pip install --user --break-system-packages scons

# Android SDK (shared with GOE's runner when it is there already)
if [ ! -x "$SDK/cmdline-tools/latest/bin/sdkmanager" ]; then
  mkdir -p "$SDK/cmdline-tools" && cd "$SDK/cmdline-tools"
  curl -sSfLo tools.zip https://dl.google.com/android/repository/commandlinetools-mac-13114758_latest.zip
  unzip -q tools.zip && rm tools.zip && mv cmdline-tools latest
fi
yes | JAVA_HOME="$JAVA_HOME" "$SDK/cmdline-tools/latest/bin/sdkmanager" --licenses >/dev/null || true
JAVA_HOME="$JAVA_HOME" "$SDK/cmdline-tools/latest/bin/sdkmanager" "platform-tools" "build-tools;$BUILD_TOOLS" \
  "platforms;android-36" "ndk;$NDK" >/dev/null

# Godot + templates in ~/godot-dl (the workflows reuse it; ~/godot-dl/godot = a launcher)
if [ "$(cat ~/godot-dl/templates/version.txt 2>/dev/null)" != "${GODOT_VERSION}.stable" ]; then
  GODOT_VERSION="$GODOT_VERSION" bash "$(dirname "$0")/../get_godot.sh"
fi

# the runner (not registered: `register` above)
mkdir -p "$RUNNER"
if [ ! -x "$RUNNER/config.sh" ]; then
  ver=$(curl -sSf https://api.github.com/repos/actions/runner/releases/latest | python3 -c 'import json,sys;print(json.load(sys.stdin)["tag_name"][1:])')
  curl -sSfL "https://github.com/actions/runner/releases/download/v$ver/actions-runner-osx-arm64-$ver.tar.gz" | tar -xz -C "$RUNNER"
fi
printf '%s\n' "JAVA_HOME=$JAVA_HOME" "ANDROID_HOME=$SDK" "ANDROID_SDK_ROOT=$SDK" \
  "ANDROID_NDK_LATEST_HOME=$SDK/ndk/$NDK" "PATH=$JAVA_HOME/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin" \
  > "$RUNNER/.env"
echo "mac-setup: NDK $NDK, build-tools $BUILD_TOOLS, Godot $(cat ~/godot-dl/templates/version.txt), runner $(grep -o '"agentName": *"[^"]*"' "$RUNNER/.runner" 2>/dev/null || echo unregistered)"
