#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "$0")" && pwd)/common.sh"

ensure_prereqs

if cluster_exists; then
  helm uninstall "$LOCALSTACK_RELEASE" -n "$LOCALSTACK_NAMESPACE" >/dev/null 2>&1 || true
  kind delete cluster --name "$CLUSTER_NAME"
else
  printf 'kind cluster %s does not exist\n' "$CLUSTER_NAME"
fi

if [[ "${1:-}" == "--purge-state" ]]; then
  rm -rf "$REPO_ROOT/.local" "$REPO_ROOT/.rendered"
  printf 'Removed local state under %s/.local and %s/.rendered\n' "$REPO_ROOT" "$REPO_ROOT"
fi
