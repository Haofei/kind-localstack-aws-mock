#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "$0")" && pwd)/common.sh"

ensure_prereqs
ensure_minio_running

printf 'MinIO API endpoint: %s\n' "$(minio_host_endpoint)"
printf 'MinIO Console URL: %s\n' "$(minio_console_endpoint)"
printf 'MinIO container: %s\n' "$MINIO_CONTAINER_NAME"
mc_local admin info local
