#!/usr/bin/env bash
set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WEB_ROOT="$PROJECT_ROOT/web"
DEPLOY_HOST="${DEPLOY_HOST:-}"
DEPLOY_USER="${DEPLOY_USER:-}"
DEPLOY_PATH="${DEPLOY_PATH:-}"
DEPLOY_PORT="${DEPLOY_PORT:-22}"
SSH_KEY_PATH="${SSH_KEY_PATH:-}"
RSYNC_EXTRA_ARGS="${RSYNC_EXTRA_ARGS:-}"
SSH_EXTRA_ARGS="${SSH_EXTRA_ARGS:-}"

if [[ -z "$DEPLOY_HOST" || -z "$DEPLOY_PATH" ]]; then
  cat >&2 <<'USAGE'
Usage:
  DEPLOY_HOST=example.com DEPLOY_USER=deploy DEPLOY_PATH=/var/www/land-of-linux ./scripts/deploy_web.sh

Optional:
  DEPLOY_PORT=22
  SSH_KEY_PATH=~/.ssh/id_ed25519
  RSYNC_EXTRA_ARGS="--dry-run"
  SSH_EXTRA_ARGS="-o StrictHostKeyChecking=accept-new"
USAGE
  exit 1
fi

if [[ ! -f "$WEB_ROOT/index.html" ]]; then
  echo "Missing web/index.html. Build the web shell first." >&2
  exit 1
fi

if [[ ! -f "$WEB_ROOT/game/index.html" ]]; then
  echo "Missing web/game/index.html. Export the Godot web build before deploying." >&2
  exit 1
fi

if ! command -v rsync >/dev/null 2>&1; then
  echo "rsync is required for deploy_web.sh." >&2
  exit 1
fi

SSH_TARGET="$DEPLOY_HOST"
if [[ -n "$DEPLOY_USER" ]]; then
  SSH_TARGET="$DEPLOY_USER@$DEPLOY_HOST"
fi

SSH_ARGS=("-p" "$DEPLOY_PORT")
if [[ -n "$SSH_KEY_PATH" ]]; then
  SSH_ARGS+=("-i" "$SSH_KEY_PATH")
fi
if [[ -n "$SSH_EXTRA_ARGS" ]]; then
  # shellcheck disable=SC2206
  SSH_ARGS+=( $SSH_EXTRA_ARGS )
fi

RSYNC_ARGS=(
  -avz
  --delete
  --delete-excluded
  --mkpath
  --exclude=.gdignore
  --exclude=*.import
  --exclude=README.md
  -e "ssh ${SSH_ARGS[*]}"
)

if [[ -n "$RSYNC_EXTRA_ARGS" ]]; then
  # shellcheck disable=SC2206
  RSYNC_ARGS+=( $RSYNC_EXTRA_ARGS )
fi

echo "Deploying $WEB_ROOT/ to $SSH_TARGET:$DEPLOY_PATH/"
rsync "${RSYNC_ARGS[@]}" "$WEB_ROOT/" "$SSH_TARGET:$DEPLOY_PATH/"

echo "Deployment complete."
