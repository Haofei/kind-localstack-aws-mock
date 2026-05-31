# kind + LocalStack AWS mock

This workspace provisions a local AWS simulation stack with:

- kind as the local Kubernetes control plane
- LocalStack Community Edition deployed by Helm inside the cluster
- host-backed persistent storage via local-path-provisioner
- repeatable smoke checks from both the host and inside the cluster
- self-managed local copies of `kind`, `kubectl`, and `helm` under `.local/bin` when they are missing
- a Docker-based AWS CLI fallback so a broken or missing host AWS CLI does not block setup

## Quick start

Direct scripts are the primary interface, so `make` is optional.

```bash
./scripts/quickstart.sh
./scripts/run-node-s3-example.sh
```

The LocalStack edge endpoint is exposed on `http://localhost:4566`.

For a fresh machine, the only hard prerequisite is a working Docker daemon plus common base tools already present on macOS/Linux such as `curl` and `tar`. The repo installs `kind`, `kubectl`, and `helm` into `.local/bin` on first use.

## What gets created

- kind cluster: `aws-mock`
- namespace: `localstack`
- Helm release: `localstack`
- storage class: `local-path-retain`
- host state path: `.local/state/local-path-provisioner`

## Version pinning

The stack pins LocalStack to `2.3.2`. Newer LocalStack images require an auth token by default, which breaks an auth-free local bootstrap. This repo chooses a stable community tag so `make up` works without any LocalStack account setup.

## Useful commands

```bash
./scripts/setup.sh
./scripts/verify.sh
./scripts/bootstrap.sh
./scripts/run-node-s3-example.sh
./scripts/teardown.sh
./scripts/teardown.sh --purge-state
```

If `make` happens to be available, the existing `Makefile` remains as a thin wrapper around the same scripts.

`make down` deletes the cluster but keeps the local state directory. `make purge-state` also removes the persisted host-side state under `.local/`.

## Access patterns

- From the host: `http://localhost:4566`
- From a pod in the cluster: `http://localstack.localstack.svc.cluster.local:4566`

AWS CLI defaults used by the scripts:

- access key: `test`
- secret key: `test`
- region: `us-east-1`

If a host `aws` binary is unavailable or broken, the scripts automatically use `amazon/aws-cli:2.13.28` through Docker.

## Enabled LocalStack services

The default profile enables a practical core set for local integration work:

- API Gateway
- CloudFormation
- DynamoDB
- EventBridge
- IAM
- CloudWatch Logs
- S3
- Secrets Manager
- SNS
- SQS
- SSM
- STS

Lambda and other container-backed runtimes are intentionally not enabled in this baseline because they require extra Docker-in-Docker or socket-mount work inside the LocalStack pod. The design keeps that extension path open.

## Files

- `docs/design.md`: architecture and tradeoffs
- `kind/kind-config.tmpl.yaml`: kind cluster template
- `helm/localstack-values.yaml`: LocalStack Helm values
- `k8s/storageclass-local-path-retain.yaml`: host-backed storage class
- `k8s/localstack-smoke-job.yaml`: in-cluster connectivity test
- `examples/node-s3-iam/`: Node.js IAM + S3 demo app
- `scripts/*.sh`: setup, bootstrap, verify, teardown automation

## Node.js demo

`./scripts/run-node-s3-example.sh` runs a small Node.js example in Docker. It:

- creates a demo bucket
- provisions an IAM user plus a narrow inline S3 policy
- issues an access key for that IAM user
- runs a Node.js app that uploads a real JSON file with those credentials

LocalStack Community on this pinned version supports IAM identities and credentials, but does not provide production-grade IAM policy enforcement. The demo still exercises the real SDK flow for user creation, key issuance, STS identity lookup, and S3 upload.
