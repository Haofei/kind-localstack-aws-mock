#!/usr/bin/env bash
set -euo pipefail

SCRIPT_PATH="${BASH_SOURCE[0]:-$0}"
SCRIPT_DIR="$(cd "$(dirname "$SCRIPT_PATH")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
ENV_FILE="$REPO_ROOT/.env"
STATE_DIR="$REPO_ROOT/.local/state/minio"
MINIO_DATA_DIR="$STATE_DIR/data"

load_repo_env() {
  if [[ ! -f "$ENV_FILE" ]]; then
    return
  fi

  set -a
  # shellcheck disable=SC1090
  source "$ENV_FILE"
  set +a
}

load_repo_env

MINIO_CONTAINER_NAME="${MINIO_CONTAINER_NAME:-minio-sandbox}"
MINIO_IMAGE="${MINIO_IMAGE:-minio/minio:latest}"
MINIO_MC_IMAGE="${MINIO_MC_IMAGE:-minio/mc:latest}"
MINIO_ROOT_USER="${MINIO_ROOT_USER:-minioadmin}"
MINIO_ROOT_PASSWORD="${MINIO_ROOT_PASSWORD:-minioadmin123}"
MINIO_API_PORT="${MINIO_API_PORT:-9000}"
MINIO_CONSOLE_PORT="${MINIO_CONSOLE_PORT:-9001}"
MINIO_DEFAULT_BUCKET="${MINIO_DEFAULT_BUCKET:-minio-policy-demo}"
AWS_REGION="${AWS_REGION:-us-east-1}"
HOST_OS="$(uname -s)"

export AWS_DEFAULT_REGION="$AWS_REGION"

require_command() {
  command -v "$1" >/dev/null 2>&1 || {
    printf 'Missing command: %s\n' "$1" >&2
    exit 1
  }
}

ensure_local_dirs() {
  mkdir -p "$MINIO_DATA_DIR"
}

ensure_prereqs() {
  require_command curl
  require_command docker
  ensure_local_dirs
  docker info >/dev/null
}

minio_host_endpoint() {
  printf 'http://localhost:%s\n' "$MINIO_API_PORT"
}

minio_console_endpoint() {
  printf 'http://localhost:%s\n' "$MINIO_CONSOLE_PORT"
}

minio_docker_host() {
  if [[ "$HOST_OS" == "Linux" ]]; then
    printf '127.0.0.1'
    return
  fi

  printf 'host.docker.internal'
}

minio_docker_endpoint() {
  printf 'http://%s:%s\n' "$(minio_docker_host)" "$MINIO_API_PORT"
}

mc_local() {
  local endpoint host_with_port
  endpoint="$(minio_docker_endpoint)"
  host_with_port="${endpoint#http://}"

  local -a docker_args=(run --rm -e "MC_HOST_local=http://${MINIO_ROOT_USER}:${MINIO_ROOT_PASSWORD}@${host_with_port}")

  if [[ "$HOST_OS" == "Linux" ]]; then
    docker_args+=(--network host)
  fi

  docker "${docker_args[@]}" "$MINIO_MC_IMAGE" "$@"
}

mc_local_with_mount() {
  local host_path="$1"
  shift

  local endpoint host_with_port
  endpoint="$(minio_docker_endpoint)"
  host_with_port="${endpoint#http://}"

  local -a docker_args=(run --rm -e "MC_HOST_local=http://${MINIO_ROOT_USER}:${MINIO_ROOT_PASSWORD}@${host_with_port}" -v "$host_path:/work")

  if [[ "$HOST_OS" == "Linux" ]]; then
    docker_args+=(--network host)
  fi

  docker "${docker_args[@]}" "$MINIO_MC_IMAGE" "$@"
}

minio_container_exists() {
  docker ps -a --format '{{.Names}}' | grep -qx "$MINIO_CONTAINER_NAME"
}

minio_is_running() {
  docker inspect -f '{{.State.Running}}' "$MINIO_CONTAINER_NAME" 2>/dev/null | grep -qx 'true'
}

wait_for_minio() {
  local health_url attempt
  health_url="$(minio_host_endpoint)/minio/health/live"

  for attempt in {1..60}; do
    if curl -fsS "$health_url" >/dev/null 2>&1; then
      return
    fi
  done

  printf 'MinIO did not become healthy at %s\n' "$health_url" >&2
  exit 1
}

start_minio_container() {
  docker run -d \
    --name "$MINIO_CONTAINER_NAME" \
    -p "$MINIO_API_PORT:9000" \
    -p "$MINIO_CONSOLE_PORT:9001" \
    -e MINIO_ROOT_USER="$MINIO_ROOT_USER" \
    -e MINIO_ROOT_PASSWORD="$MINIO_ROOT_PASSWORD" \
    -v "$MINIO_DATA_DIR:/data" \
    "$MINIO_IMAGE" \
    server /data --console-address ':9001' >/dev/null
}

ensure_minio_running() {
  if minio_is_running; then
    wait_for_minio
    return
  fi

  if minio_container_exists; then
    docker start "$MINIO_CONTAINER_NAME" >/dev/null
  else
    start_minio_container
  fi

  wait_for_minio
}

ensure_minio_bucket() {
  local bucket_name="$1"
  mc_local mb --ignore-existing "local/$bucket_name" >/dev/null
}
