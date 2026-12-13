#!/usr/bin/env bash
# Downloads Godot (editor, headless use) + the export templates CI needs into ~/godot-dl; ~/godot-dl/godot is the
# binary on Linux and a launcher on macOS. GitHub-hosted runs cache the folder; the Mac runner keeps it between runs.
set -euo pipefail
v="${GODOT_VERSION:?GODOT_VERSION}"
base="https://github.com/godotengine/godot/releases/download/${v}-stable"
rm -rf ~/godot-dl && mkdir -p ~/godot-dl/templates && cd ~/godot-dl
if [ "$(uname -s)" = Darwin ]; then
  curl -sSLo godot.zip "$base/Godot_v${v}-stable_macos.universal.zip"
  unzip -q godot.zip && rm godot.zip
  printf '#!/bin/sh\nexec "%s/Godot.app/Contents/MacOS/Godot" "$@"\n' "$PWD" > godot && chmod +x godot
else
  curl -sSLo godot.zip "$base/Godot_v${v}-stable_linux.x86_64.zip"
  unzip -q godot.zip && mv "Godot_v${v}-stable_linux.x86_64" godot && rm godot.zip
fi
curl -sSLo templates.tpz "$base/Godot_v${v}-stable_export_templates.tpz"
unzip -j templates.tpz templates/android_release.apk templates/android_debug.apk \
  templates/linux_release.x86_64 templates/linux_debug.x86_64 templates/version.txt -d templates
rm templates.tpz
ls -la ~/godot-dl ~/godot-dl/templates
