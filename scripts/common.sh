#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
LOCAL_BIN_DIR="$REPO_ROOT/.local/bin"
TOOLS_CACHE_DIR="$REPO_ROOT/.local/cache"

CLUSTER_NAME="aws-mock"
KIND_CONTEXT="kind-$CLUSTER_NAME"
LOCALSTACK_NAMESPACE="localstack"
LOCALSTACK_RELEASE="localstack"
LOCALSTACK_CHART="localstack/localstack"
LOCALSTACK_CHART_VERSION="0.7.0"
LOCALSTACK_VALUES="$REPO_ROOT/helm/localstack-values.yaml"
LOCALSTACK_URL="http://localhost:4566"
LOCAL_PATH_MANIFEST_URL="https://raw.githubusercontent.com/rancher/local-path-provisioner/v0.0.36/deploy/local-path-storage.yaml"
STATE_DIR="$REPO_ROOT/.local/state/local-path-provisioner"
RENDERED_DIR="$REPO_ROOT/.rendered"
RENDERED_KIND_CONFIG="$RENDERED_DIR/kind-config.yaml"
AWS_REGION="us-east-1"
AWS_CLI_IMAGE="${AWS_CLI_IMAGE:-amazon/aws-cli:2.13.28}"
KIND_VERSION="${KIND_VERSION:-v0.29.0}"
KUBECTL_VERSION="${KUBECTL_VERSION:-v1.35.0}"
HELM_VERSION="${HELM_VERSION:-v3.19.0}"
HOST_OS="$(uname -s)"
HOST_ARCH="$(uname -m)"

export PATH="$LOCAL_BIN_DIR:$PATH"
export AWS_ACCESS_KEY_ID="${AWS_ACCESS_KEY_ID:-test}"
export AWS_SECRET_ACCESS_KEY="${AWS_SECRET_ACCESS_KEY:-test}"
export AWS_DEFAULT_REGION="${AWS_DEFAULT_REGION:-$AWS_REGION}"
export AWS_EC2_METADATA_DISABLED="true"
export AWS_PAGER=""

normalize_os() {
  case "$1" in
    Darwin)
      printf 'darwin'
      ;;
    Linux)
      printf 'linux'
      ;;
    *)
      printf 'Unsupported OS: %s\n' "$1" >&2
      exit 1
      ;;
  esac
}

normalize_arch() {
  case "$1" in
    x86_64|amd64)
      printf 'amd64'
      ;;
    arm64|aarch64)
      printf 'arm64'
      ;;
    *)
      printf 'Unsupported architecture: %s\n' "$1" >&2
      exit 1
      ;;
  esac
}

ensure_local_dirs() {
  mkdir -p "$LOCAL_BIN_DIR" "$TOOLS_CACHE_DIR" "$STATE_DIR" "$RENDERED_DIR"
}

download_file() {
  local url="$1"
  local output_path="$2"

  curl -fsSL "$url" -o "$output_path"
}

install_kind() {
  local os_name arch_name download_path

  os_name="$(normalize_os "$HOST_OS")"
  arch_name="$(normalize_arch "$HOST_ARCH")"
  download_path="$TOOLS_CACHE_DIR/kind-${KIND_VERSION}-${os_name}-${arch_name}"

  printf 'Installing kind %s into %s\n' "$KIND_VERSION" "$LOCAL_BIN_DIR"
  download_file "https://kind.sigs.k8s.io/dl/${KIND_VERSION}/kind-${os_name}-${arch_name}" "$download_path"
  install -m 0755 "$download_path" "$LOCAL_BIN_DIR/kind"
}

install_kubectl() {
  local os_name arch_name download_path

  os_name="$(normalize_os "$HOST_OS")"
  arch_name="$(normalize_arch "$HOST_ARCH")"
  download_path="$TOOLS_CACHE_DIR/kubectl-${KUBECTL_VERSION}-${os_name}-${arch_name}"

  printf 'Installing kubectl %s into %s\n' "$KUBECTL_VERSION" "$LOCAL_BIN_DIR"
  download_file "https://dl.k8s.io/release/${KUBECTL_VERSION}/bin/${os_name}/${arch_name}/kubectl" "$download_path"
  install -m 0755 "$download_path" "$LOCAL_BIN_DIR/kubectl"
}

install_helm() {
  local os_name arch_name tarball_path temp_dir

  os_name="$(normalize_os "$HOST_OS")"
  arch_name="$(normalize_arch "$HOST_ARCH")"
  tarball_path="$TOOLS_CACHE_DIR/helm-${HELM_VERSION}-${os_name}-${arch_name}.tar.gz"
  temp_dir="$(mktemp -d)"

  printf 'Installing helm %s into %s\n' "$HELM_VERSION" "$LOCAL_BIN_DIR"
  download_file "https://get.helm.sh/helm-${HELM_VERSION}-${os_name}-${arch_name}.tar.gz" "$tarball_path"
  tar -C "$temp_dir" -xzf "$tarball_path"
  install -m 0755 "$temp_dir/${os_name}-${arch_name}/helm" "$LOCAL_BIN_DIR/helm"
  rm -rf "$temp_dir"
}

require_command() {
  command -v "$1" >/dev/null 2>&1 || {
    printf 'Missing command: %s\n' "$1" >&2
    exit 1
  }
}

ensure_cli_tool() {
  local tool_name="$1"

  if command -v "$tool_name" >/dev/null 2>&1; then
    return
  fi

  require_command curl
  ensure_local_dirs

  case "$tool_name" in
    kind)
      install_kind
      ;;
    kubectl)
      install_kubectl
      ;;
    helm)
      require_command tar
      install_helm
      ;;
    *)
      printf 'Unsupported managed tool: %s\n' "$tool_name" >&2
      exit 1
      ;;
  esac
}

ensure_prereqs() {
  require_command docker
  ensure_cli_tool kind
  ensure_cli_tool kubectl
  ensure_cli_tool helm
  docker info >/dev/null
}

cluster_exists() {
  kind get clusters | grep -qx "$CLUSTER_NAME"
}

ensure_kind_context() {
  kubectl config use-context "$KIND_CONTEXT" >/dev/null
}

render_kind_config() {
  ensure_local_dirs
  sed "s|__LOCAL_PATH_ROOT__|$STATE_DIR|g" "$REPO_ROOT/kind/kind-config.tmpl.yaml" > "$RENDERED_KIND_CONFIG"
}

host_aws_cli_works() {
  command -v aws >/dev/null 2>&1 || return 1
  aws --version >/dev/null 2>&1
}

aws_local() {
  if host_aws_cli_works; then
    aws --no-cli-pager --endpoint-url="$LOCALSTACK_URL" --region "$AWS_REGION" "$@"
    return
  fi

  local endpoint_url="$LOCALSTACK_URL"
  local -a docker_args=(run --rm -e AWS_ACCESS_KEY_ID -e AWS_SECRET_ACCESS_KEY -e AWS_DEFAULT_REGION -e AWS_EC2_METADATA_DISABLED -e AWS_PAGER -v "$PWD:/work" -w /work)

  if [[ "$HOST_OS" == "Linux" ]]; then
    docker_args+=(--network host)
  else
    endpoint_url="http://host.docker.internal:4566"
  fi

  docker "${docker_args[@]}" "$AWS_CLI_IMAGE" --no-cli-pager --endpoint-url="$endpoint_url" --region "$AWS_REGION" "$@"
}
