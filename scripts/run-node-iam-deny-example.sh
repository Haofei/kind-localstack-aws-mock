#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "$0")" && pwd)/common.sh"

ensure_prereqs
ensure_minio_running

suffix="$(date +%s)"
minio_user_name="${MINIO_USER_NAME:-node-iam-deny-$suffix}"
minio_user_password="${MINIO_USER_PASSWORD:-node-iam-deny-$suffix-secret}"
bucket_name="${BUCKET_NAME:-iam-deny-$suffix}"

mc_local admin user add local "$minio_user_name" "$minio_user_password" >/dev/null

example_endpoint="$(minio_docker_endpoint)"
docker_args=(run --rm)

if [[ "$HOST_OS" == "Linux" ]]; then
  docker_args+=(--network host)
fi

docker_args+=(
  --user "$(id -u):$(id -g)"
  -e HOME=/tmp
  -e npm_config_cache=/tmp/npm-cache
  -e MINIO_ENDPOINT="$example_endpoint"
  -e AWS_REGION="$AWS_REGION"
  -e AWS_ACCESS_KEY_ID="$minio_user_name"
  -e AWS_SECRET_ACCESS_KEY="$minio_user_password"
  -e BUCKET_NAME="$bucket_name"
  -e MINIO_USER_NAME="$minio_user_name"
  -v "$REPO_ROOT/examples/node-s3-iam:/app"
  -w /app
)

docker "${docker_args[@]}" node:20-bookworm bash -lc 'npm install --no-audit --no-fund --package-lock=false && node deny-create-bucket.mjs'