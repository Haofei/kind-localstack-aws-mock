#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd "$(dirname "$0")" && pwd)"

"$script_dir/setup.sh"
"$script_dir/bootstrap.sh"
"$script_dir/verify.sh"

printf 'Quickstart complete. Run %s/run-node-s3-example.sh for the MinIO prefix-policy demo.\n' "$script_dir"
printf 'Run %s/run-node-iam-deny-example.sh for the CreateBucket permission-denied demo.\n' "$script_dir"