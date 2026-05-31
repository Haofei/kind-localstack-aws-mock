# Design

## Goals

- Run a local S3-compatible service with real policy enforcement
- Keep setup to one Docker daemon and a few shell scripts
- Preserve object data and MinIO metadata across restarts
- Make permission-denied behavior easy to reproduce from a Node.js app

## Topology

```mermaid
flowchart LR
    Host[Host machine]\nlocalhost:9000 --> MinIO[MinIO container]
    Host --> Console[MinIO console]\nlocalhost:9001
    MinIO --> Data[Bind mount]\n.local/state/minio/data
    Demo[Node demo container] --> MinIO
    Admin[mc client container] --> MinIO
```

## Main decisions

### MinIO instead of a broader AWS emulator

The project only needs one thing to be true: an app should make a real S3-compatible request and fail with `AccessDenied` when its credentials do not have permission. MinIO does that reliably for S3 operations, while keeping the setup much simpler than a full AWS emulator.

### Docker-only runtime

The setup script starts a single MinIO container directly with Docker and persists state through a host bind mount.

That keeps startup fast, removes cluster troubleshooting, and makes the project more portable across laptops and CI runners.

### Dockerized admin client

The scripts use `minio/mc` in Docker instead of assuming a host-side `mc` binary. This keeps the machine prerequisites small and avoids a second manual installation step.

### Two focused demos

The repo now has two policy-focused Node demos:

- a prefix-restricted upload demo that allows `incoming/*` but expects `AccessDenied` for `restricted/*`
- a bucket-creation demo that expects `CreateBucket` to fail for a user without that permission

Both demos provision the MinIO user and policy in the shell layer, then run the Node app with only the scoped access key and secret.

## Persistence model

MinIO stores its data under `.local/state/minio/data`. Removing the container with `./scripts/teardown.sh` keeps that data. Running `./scripts/teardown.sh --purge-state` removes both the container and the local data directory.

## Non-goals

- Emulating non-S3 AWS services
- Reproducing full AWS IAM semantics across every service
- Running the storage service inside Kubernetes

Those concerns belonged to the previous, broader version of this repo, but they are not required for the narrower permission-denied testing goal here.
