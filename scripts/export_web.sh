#!/usr/bin/env bash
set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PRESET_NAME="${GODOT_WEB_PRESET:-Web}"
EXPORT_HTML_PATH="${GODOT_WEB_EXPORT_HTML_PATH:-web/game/index.html}"
EXPORT_DIR="${GODOT_WEB_EXPORT_DIR:-web/game}"
GODOT_BIN="${GODOT_BIN:-}"

if [[ -z "$GODOT_BIN" ]]; then
  if command -v godot4 >/dev/null 2>&1; then
    GODOT_BIN="$(command -v godot4)"
  elif command -v godot4-headless >/dev/null 2>&1; then
    GODOT_BIN="$(command -v godot4-headless)"
  elif [[ -x "$HOME/.local/opt/godot/4.6.1-stable/Godot_v4.6.1-stable_linux.x86_64" ]]; then
    GODOT_BIN="$HOME/.local/opt/godot/4.6.1-stable/Godot_v4.6.1-stable_linux.x86_64"
  else
    echo "No Godot binary found. Set GODOT_BIN to a Godot 4 editor binary." >&2
    exit 1
  fi
fi

if [[ ! -f "$PROJECT_ROOT/export_presets.cfg" ]]; then
  echo "Missing export_presets.cfg in project root." >&2
  exit 1
fi

mkdir -p "$PROJECT_ROOT/$(dirname "$EXPORT_HTML_PATH")"
mkdir -p "$PROJECT_ROOT/$EXPORT_DIR"

echo "Using Godot binary: $GODOT_BIN"
echo "Export preset: $PRESET_NAME"
echo "Export html: $EXPORT_HTML_PATH"
echo "Export dir: $EXPORT_DIR"

# Remove any previous build files inside the target directory but keep the readme.
find "$PROJECT_ROOT/$EXPORT_DIR" -mindepth 1 ! -name 'README.md' -exec rm -rf {} +

# Clean up stale root-level files from the earlier broken export flow.
find "$PROJECT_ROOT/web" -maxdepth 1 -type f \( \
  -name 'game.html' -o \
  -name 'game.js' -o \
  -name 'game.pck' -o \
  -name 'game.wasm' -o \
  -name 'game.png' -o \
  -name 'game.icon.png' -o \
  -name 'game.apple-touch-icon.png' -o \
  -name 'game.audio.worklet.js' -o \
  -name 'game.audio.position.worklet.js' -o \
  -name 'game.zip' -o \
  -name 'game.apple-touch-icon.png.import' -o \
  -name 'game.icon.png.import' -o \
  -name 'game.png.import' \
\) -delete

XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-/tmp}" \
XDG_CACHE_HOME="${XDG_CACHE_HOME:-/tmp}" \
"$GODOT_BIN" --headless --path "$PROJECT_ROOT" --export-release "$PRESET_NAME" "$EXPORT_HTML_PATH"

echo "Web export written to $PROJECT_ROOT/$EXPORT_DIR"
