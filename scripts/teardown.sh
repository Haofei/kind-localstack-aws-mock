#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "$0")" && pwd)/common.sh"

ensure_prereqs

if minio_container_exists; then
  docker rm -f "$MINIO_CONTAINER_NAME" >/dev/null
  printf 'Removed MinIO container %s\n' "$MINIO_CONTAINER_NAME"
else
  printf 'MinIO container %s does not exist\n' "$MINIO_CONTAINER_NAME"
fi

if [[ "${1:-}" == "--purge-state" ]]; then
  rm -rf "$REPO_ROOT/.local" "$REPO_ROOT/.rendered"
  printf 'Removed local state under %s/.local\n' "$REPO_ROOT"
fi
