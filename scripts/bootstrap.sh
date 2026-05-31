#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "$0")" && pwd)/common.sh"

ensure_prereqs
ensure_kind_context
aws_local sts get-caller-identity >/dev/null

BUCKET_NAME="${BUCKET_NAME:-aws-mock-demo}"
QUEUE_NAME="${QUEUE_NAME:-aws-mock-demo-queue}"
TABLE_NAME="${TABLE_NAME:-aws-mock-demo-table}"
SECRET_NAME="${SECRET_NAME:-aws/mock/demo}"

if ! aws_local s3api head-bucket --bucket "$BUCKET_NAME" >/dev/null 2>&1; then
  aws_local s3 mb "s3://$BUCKET_NAME" >/dev/null
fi

if ! aws_local sqs get-queue-url --queue-name "$QUEUE_NAME" >/dev/null 2>&1; then
  aws_local sqs create-queue --queue-name "$QUEUE_NAME" >/dev/null
fi

if ! aws_local dynamodb describe-table --table-name "$TABLE_NAME" >/dev/null 2>&1; then
  aws_local dynamodb create-table \
    --table-name "$TABLE_NAME" \
    --attribute-definitions AttributeName=id,AttributeType=S \
    --key-schema AttributeName=id,KeyType=HASH \
    --billing-mode PAY_PER_REQUEST >/dev/null
fi

if ! aws_local secretsmanager describe-secret --secret-id "$SECRET_NAME" >/dev/null 2>&1; then
  aws_local secretsmanager create-secret \
    --name "$SECRET_NAME" \
    --secret-string '{"stage":"local","owner":"kind"}' >/dev/null
fi

aws_local s3 ls
aws_local sqs list-queues
aws_local dynamodb list-tables
aws_local secretsmanager list-secrets --query 'SecretList[].Name'
