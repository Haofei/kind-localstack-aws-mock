#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "$0")" && pwd)/common.sh"

ensure_prereqs
ensure_kind_context

kubectl wait -n "$LOCALSTACK_NAMESPACE" --for=condition=Available=True deployment/localstack --timeout=300s

aws_local sts get-caller-identity
aws_local s3 ls
aws_local sqs list-queues
aws_local dynamodb list-tables

kubectl delete job/localstack-smoke -n default --ignore-not-found
kubectl apply -f "$REPO_ROOT/k8s/localstack-smoke-job.yaml"

if ! kubectl wait --for=condition=Complete=True job/localstack-smoke -n default --timeout=180s; then
  kubectl logs -n default job/localstack-smoke || true
  exit 1
fi

kubectl logs -n default job/localstack-smoke
