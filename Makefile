PATH := $(CURDIR)/.local/bin:$(PATH)

SHELL := /bin/bash

.PHONY: up bootstrap verify status down purge-state demo-node-s3 quickstart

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

status:
	kubectl config use-context kind-aws-mock >/dev/null
	kubectl get pods -A
	kubectl get pvc -A

down:
	./scripts/teardown.sh

purge-state:
	./scripts/teardown.sh --purge-state
