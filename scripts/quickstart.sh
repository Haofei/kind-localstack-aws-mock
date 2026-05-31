#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd "$(dirname "$0")" && pwd)"

"$script_dir/setup.sh"
"$script_dir/bootstrap.sh"
"$script_dir/verify.sh"

printf 'Quickstart complete. Run %s/run-node-s3-example.sh for the Node.js IAM + S3 demo.\n' "$script_dir"