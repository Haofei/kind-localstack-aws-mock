PATH := $(CURDIR)/.local/bin:$(PATH)

SHELL := /bin/bash

.PHONY: up bootstrap verify status down purge-state demo-node-s3 demo-node-iam-deny quickstart

quickstart:
	./scripts/quickstart.sh

up:
	./scripts/setup.sh

bootstrap:
	./scripts/bootstrap.sh

verify:
	./scripts/verify.sh

demo-node-s3:
	./scripts/run-node-s3-example.sh

demo-node-iam-deny:
	./scripts/run-node-iam-deny-example.sh

status:
	docker ps --filter name=minio-sandbox
	@if [ -d .local/state/minio ]; then ls -la .local/state/minio; else echo '.local/state/minio is missing'; fi

down:
	./scripts/teardown.sh

purge-state:
	./scripts/teardown.sh --purge-state
