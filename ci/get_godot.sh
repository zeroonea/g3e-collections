#!/usr/bin/env bash
# Downloads Godot (Linux editor, headless use) + the export templates CI needs into ~/godot-dl (cached by the workflows).
set -euo pipefail
v="${GODOT_VERSION:?GODOT_VERSION}"
base="https://github.com/godotengine/godot/releases/download/${v}-stable"
rm -rf ~/godot-dl && mkdir -p ~/godot-dl/templates && cd ~/godot-dl
curl -sSLo godot.zip "$base/Godot_v${v}-stable_linux.x86_64.zip"
unzip -q godot.zip && mv "Godot_v${v}-stable_linux.x86_64" godot && rm godot.zip
curl -sSLo templates.tpz "$base/Godot_v${v}-stable_export_templates.tpz"
unzip -j templates.tpz templates/android_release.apk templates/android_debug.apk \
  templates/linux_release.x86_64 templates/linux_debug.x86_64 templates/version.txt -d templates
rm templates.tpz
ls -la ~/godot-dl ~/godot-dl/templates
