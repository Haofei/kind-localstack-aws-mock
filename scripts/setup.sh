#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "$0")" && pwd)/common.sh"

ensure_prereqs
render_kind_config

if cluster_exists; then
  printf 'kind cluster %s already exists\n' "$CLUSTER_NAME"
else
  kind create cluster --name "$CLUSTER_NAME" --config "$RENDERED_KIND_CONFIG"
fi

ensure_kind_context

kubectl apply -f "$LOCAL_PATH_MANIFEST_URL"
kubectl apply -f "$REPO_ROOT/k8s/storageclass-local-path-retain.yaml"
kubectl wait -n local-path-storage --for=condition=Available=True deployment/local-path-provisioner --timeout=180s

helm repo add localstack https://helm.localstack.cloud >/dev/null 2>&1 || true
helm repo update >/dev/null

helm upgrade --install "$LOCALSTACK_RELEASE" "$LOCALSTACK_CHART" \
  --version "$LOCALSTACK_CHART_VERSION" \
  --namespace "$LOCALSTACK_NAMESPACE" \
  --create-namespace \
  --values "$LOCALSTACK_VALUES" \
  --wait \
  --timeout 10m

kubectl wait -n "$LOCALSTACK_NAMESPACE" --for=condition=Available=True deployment/localstack --timeout=300s

printf 'LocalStack endpoint: %s\n' "$LOCALSTACK_URL"
aws_local sts get-caller-identity
