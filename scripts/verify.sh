#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "$0")" && pwd)/common.sh"

ensure_prereqs
ensure_minio_running
ensure_minio_bucket "$MINIO_DEFAULT_BUCKET"

curl -fsS "$(minio_host_endpoint)/minio/health/live" >/dev/null

printf 'Verified MinIO at %s\n' "$(minio_host_endpoint)"
mc_local ls local
mc_local admin info local
