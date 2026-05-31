#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "$0")" && pwd)/common.sh"

ensure_prereqs
ensure_kind_context
aws_local sts get-caller-identity >/dev/null

suffix="$(date +%s)"
bucket_name="${BUCKET_NAME:-app-documents-$suffix}"
iam_user_name="${IAM_USER_NAME:-node-s3-uploader-$suffix}"
policy_name="${POLICY_NAME:-node-s3-write-$suffix}"
object_key="${OBJECT_KEY:-incoming/customer-profile.json}"
payload_file="${PAYLOAD_FILE:-./customer-profile.json}"

if ! aws_local s3api head-bucket --bucket "$bucket_name" >/dev/null 2>&1; then
  aws_local s3 mb "s3://$bucket_name" >/dev/null
fi

aws_local iam create-user --user-name "$iam_user_name" >/dev/null

policy_document="$(cat <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": ["s3:ListBucket"],
      "Resource": ["arn:aws:s3:::$bucket_name"]
    },
    {
      "Effect": "Allow",
      "Action": ["s3:PutObject", "s3:GetObject"],
      "Resource": ["arn:aws:s3:::$bucket_name/*"]
    }
  ]
}
EOF
)"

aws_local iam put-user-policy \
  --user-name "$iam_user_name" \
  --policy-name "$policy_name" \
  --policy-document "$policy_document" >/dev/null

read -r access_key_id secret_access_key <<<"$(aws_local iam create-access-key --user-name "$iam_user_name" --query 'AccessKey.[AccessKeyId,SecretAccessKey]' --output text)"

example_endpoint="http://host.docker.internal:4566"
docker_args=(run --rm --user "$(id -u):$(id -g)" -e HOME=/tmp -e npm_config_cache=/tmp/npm-cache -e LOCALSTACK_ENDPOINT="$example_endpoint" -e AWS_REGION="$AWS_REGION" -e AWS_ACCESS_KEY_ID="$access_key_id" -e AWS_SECRET_ACCESS_KEY="$secret_access_key" -e BUCKET_NAME="$bucket_name" -e OBJECT_KEY="$object_key" -e PAYLOAD_FILE="$payload_file" -e IAM_USER_NAME="$iam_user_name" -v "$REPO_ROOT/examples/node-s3-iam:/app" -w /app)

if [[ "$HOST_OS" == "Linux" ]]; then
  example_endpoint="$LOCALSTACK_URL"
  docker_args=(run --rm --network host --user "$(id -u):$(id -g)" -e HOME=/tmp -e npm_config_cache=/tmp/npm-cache -e LOCALSTACK_ENDPOINT="$example_endpoint" -e AWS_REGION="$AWS_REGION" -e AWS_ACCESS_KEY_ID="$access_key_id" -e AWS_SECRET_ACCESS_KEY="$secret_access_key" -e BUCKET_NAME="$bucket_name" -e OBJECT_KEY="$object_key" -e PAYLOAD_FILE="$payload_file" -e IAM_USER_NAME="$iam_user_name" -v "$REPO_ROOT/examples/node-s3-iam:/app" -w /app)
fi

docker "${docker_args[@]}" node:20-bookworm bash -lc 'npm install --no-audit --no-fund --package-lock=false && node index.mjs'