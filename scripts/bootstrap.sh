#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "$0")" && pwd)/common.sh"

ensure_prereqs
ensure_minio_running

bucket_name="${BUCKET_NAME:-$MINIO_DEFAULT_BUCKET}"

ensure_minio_bucket "$bucket_name"

printf 'Bootstrapped MinIO bucket: %s\n' "$bucket_name"
mc_local ls local
