# Design

## Goals

- Run a local AWS simulation that is easy to recreate
- Keep the control plane inside kind so local workloads can test against a Kubernetes-native environment
- Expose a stable host endpoint for SDK and CLI usage
- Preserve LocalStack data across pod restarts and normal Helm upgrades
- Keep the baseline simple enough to debug on a laptop

## Topology

```mermaid
flowchart LR
    Host[Host machine]\nlocalhost:4566 --> Kind[kind control-plane node]
    Kind --> NodePort[NodePort 31566]
    NodePort --> LS[LocalStack service]\nlocalstack.localstack.svc.cluster.local:4566
    LS --> PVC[PVC]\nlocal-path-retain
    PVC --> HostPath[Host path]\n.local/state/local-path-provisioner
    Workloads[Pods in kind] --> LS
    Host --> LS
```

## Main decisions

### LocalStack runs inside kind

This keeps network behavior consistent for in-cluster apps, avoids a split setup where some parts live on the host and some in Kubernetes, and makes namespace-scoped debugging straightforward.

### LocalStack CE instead of Pro defaults

The upstream Helm chart defaults to `localstack/localstack-pro`. This design overrides the image to `localstack/localstack` so the stack works without an auth token.

In practice, newer `localstack/localstack` images also push users toward token-based activation. To keep this repo zero-auth and reproducible, the baseline pins the image to `2.3.2`, which is a stable community tag that boots without any LocalStack account setup.

### NodePort mapped to localhost:4566

The chart already exposes the edge port as NodePort `31566`. The kind cluster maps host port `4566` to that node port so host tooling can use the standard LocalStack endpoint.

### Host-backed persistence through local-path-provisioner

kind does not provide dynamic persistent storage by default. The design installs `local-path-provisioner` and mounts a host directory into the kind node at `/opt/local-path-provisioner`.

The custom storage class uses a deterministic path pattern:

```text
{{ .PVC.Namespace }}/{{ .PVC.Name }}/
```

That keeps the on-host directory stable for the same PVC name and namespace.

### Local tooling is bootstrapped into the repo

The scripts install `kind`, `kubectl`, and `helm` into `.local/bin` when they are missing. This keeps setup self-contained and avoids assuming the machine already has a Kubernetes CLI toolchain installed.

Host AWS CLI is optional. When it is missing or broken, the scripts fall back to `amazon/aws-cli:2.13.28` in Docker for bootstrap and verification calls. That version is compatible with the pinned LocalStack release for SQS and the rest of the baseline checks.

### Demo app uses infra-provisioned IAM credentials

The Node.js example is intentionally split into two layers:

- shell bootstrap creates the bucket, IAM user, inline policy, and access key
- the Node.js app only uses those issued credentials to upload a file and confirm its caller identity

That is closer to a real application boundary than having the app create its own IAM user at runtime, and it keeps the demo code small.

## Enabled service profile

The baseline enables:

- `apigateway`
- `cloudformation`
- `dynamodb`
- `events`
- `iam`
- `logs`
- `s3`
- `secretsmanager`
- `sns`
- `sqs`
- `ssm`
- `sts`

This covers most local application development flows: storage, queues, notifications, config/secrets, tables, eventing, and identity stubs.

## Non-goals in the baseline

- Lambda runtime execution inside containers
- ECS or EKS emulation
- multi-node HA Kubernetes testing
- production-grade IAM fidelity

These are possible extensions, but they add meaningful complexity and are not needed for a fast local feedback loop.

## Extension path

If you later need Lambda execution, the next design step is to enable Docker access for the LocalStack pod, either with Docker-in-Docker or a controlled socket mount. That should be added deliberately because it changes the security and runtime model of the cluster.
