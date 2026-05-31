# MinIO Policy Sandbox

This workspace provisions a local MinIO instance for one job: testing how an app behaves when S3-compatible credentials do not have enough permission.

The stack is intentionally simple:

- one Docker container for MinIO
- host-backed persistence under `.local/state/minio`
- Dockerized `mc` usage from the shell scripts, so no host MinIO client install is required
- Node.js examples that exercise real `AccessDenied` failures against MinIO policies

## Quick start

Direct scripts are the primary interface, so `make` is optional.

```bash
./scripts/quickstart.sh
./scripts/run-node-s3-example.sh
./scripts/run-node-iam-deny-example.sh
```

The MinIO API is exposed on `http://localhost:9000` and the MinIO console is exposed on `http://localhost:9001`.

The repo-root `.env` file is optional. If present, the scripts read `MINIO_ROOT_USER` and `MINIO_ROOT_PASSWORD`. If it is absent, the scripts fall back to local defaults.

For a fresh machine, the only hard prerequisites are a working Docker daemon and `curl`.

## What gets created

- Docker container: `minio-sandbox`
- host state path: `.local/state/minio/data`
- default bootstrap bucket: `minio-policy-demo`

## Useful commands

```bash
./scripts/setup.sh
./scripts/bootstrap.sh
./scripts/verify.sh
./scripts/run-node-s3-example.sh
./scripts/run-node-iam-deny-example.sh
./scripts/teardown.sh
./scripts/teardown.sh --purge-state
```

If `make` is available, the `Makefile` remains a thin wrapper around the same scripts.

`make down` removes the MinIO container and keeps the on-disk state. `make purge-state` also removes `.local/`.

## Files

- `docs/design.md`: architecture and tradeoffs
- `examples/node-s3-iam/`: Node.js S3 policy demos
- `scripts/*.sh`: setup, bootstrap, verify, teardown, and demo automation

## Node.js demos

`./scripts/run-node-s3-example.sh` provisions a MinIO user with a policy that only allows writes under the configured prefix. It then runs a Node.js app that:

- uploads a real JSON file into the allowed prefix
- confirms the object metadata with `HeadObject`
- attempts a second upload outside the granted prefix
- expects MinIO to return `AccessDenied`

`./scripts/run-node-iam-deny-example.sh` provisions a MinIO user with no bucket-creation permission and runs a smaller Node.js app that attempts `CreateBucket`. The demo expects a permission failure and exits non-zero only if bucket creation unexpectedly succeeds.

## GitHub Actions

The repository includes a CI workflow at `.github/workflows/ci.yml` that runs:

- `./scripts/quickstart.sh`
- `./scripts/run-node-s3-example.sh`
- `./scripts/run-node-iam-deny-example.sh`
