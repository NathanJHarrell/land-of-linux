#!/usr/bin/env bash
set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WEB_ROOT="$PROJECT_ROOT/web"
LOCAL_DEPLOY_DIR="${LOCAL_DEPLOY_DIR:-$PROJECT_ROOT/deploy/local-web}"

if [[ ! -f "$WEB_ROOT/index.html" ]]; then
  echo "Missing web/index.html. Build the web shell first." >&2
  exit 1
fi

if [[ ! -f "$WEB_ROOT/game/index.html" ]]; then
  echo "Missing web/game/index.html. Export the Godot web build before deploying." >&2
  exit 1
fi

mkdir -p "$LOCAL_DEPLOY_DIR"

echo "Deploying $WEB_ROOT/ to $LOCAL_DEPLOY_DIR/"
rsync -av --delete \
  --delete-excluded \
  --exclude=.gdignore \
  --exclude='*.import' \
  --exclude='README.md' \
  "$WEB_ROOT/" "$LOCAL_DEPLOY_DIR/"

echo "Local deployment complete: $LOCAL_DEPLOY_DIR"
