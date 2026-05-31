#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "$0")" && pwd)/common.sh"

ensure_prereqs
ensure_minio_running

suffix="$(date +%s)"
bucket_name="${BUCKET_NAME:-app-documents-$suffix}"
minio_user_name="${MINIO_USER_NAME:-node-s3-uploader-$suffix}"
minio_user_password="${MINIO_USER_PASSWORD:-node-s3-uploader-$suffix-secret}"
policy_name="${POLICY_NAME:-incoming-only-$suffix}"
allowed_prefix="${ALLOWED_PREFIX:-incoming/}"
object_key="${OBJECT_KEY:-${allowed_prefix}customer-profile.json}"
denied_object_key="${DENIED_OBJECT_KEY:-restricted/customer-profile.json}"
payload_file="${PAYLOAD_FILE:-./customer-profile.json}"
policy_file="$(mktemp)"
trap 'rm -f "$policy_file"' EXIT

if [[ "$denied_object_key" == "$allowed_prefix"* ]]; then
  printf 'DENIED_OBJECT_KEY (%s) must be outside ALLOWED_PREFIX (%s)\n' "$denied_object_key" "$allowed_prefix" >&2
  exit 1
fi

ensure_minio_bucket "$bucket_name"

cat >"$policy_file" <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": ["s3:GetBucketLocation"],
      "Resource": ["arn:aws:s3:::$bucket_name"]
    },
    {
      "Effect": "Allow",
      "Action": ["s3:ListBucket"],
      "Resource": ["arn:aws:s3:::$bucket_name"],
      "Condition": {
        "StringLike": {
          "s3:prefix": ["$allowed_prefix", "${allowed_prefix}*"]
        }
      }
    },
    {
      "Effect": "Allow",
      "Action": ["s3:PutObject", "s3:GetObject"],
      "Resource": ["arn:aws:s3:::$bucket_name/${allowed_prefix}*"]
    }
  ]
}
EOF

mc_local admin user add local "$minio_user_name" "$minio_user_password" >/dev/null
mc_local_with_mount "$(dirname "$policy_file")" admin policy create local "$policy_name" "/work/$(basename "$policy_file")" >/dev/null
mc_local admin policy attach local "$policy_name" --user "$minio_user_name" >/dev/null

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
  -e ALLOWED_PREFIX="$allowed_prefix"
  -e OBJECT_KEY="$object_key"
  -e DENIED_OBJECT_KEY="$denied_object_key"
  -e PAYLOAD_FILE="$payload_file"
  -e MINIO_USER_NAME="$minio_user_name"
  -e POLICY_NAME="$policy_name"
  -v "$REPO_ROOT/examples/node-s3-iam:/app"
  -w /app
)

docker "${docker_args[@]}" node:20-bookworm bash -lc 'npm install --no-audit --no-fund --package-lock=false && node index.mjs'