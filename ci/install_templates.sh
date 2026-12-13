#!/usr/bin/env bash
# Puts ~/godot-dl/templates where Godot looks for its export templates (Linux or macOS).
set -euo pipefail
v="${GODOT_VERSION:?GODOT_VERSION}"
if [ "$(uname -s)" = Darwin ]; then dest="$HOME/Library/Application Support/Godot/export_templates/${v}.stable"
else dest="$HOME/.local/share/godot/export_templates/${v}.stable"; fi
mkdir -p "$dest" && cp ~/godot-dl/templates/* "$dest/"
