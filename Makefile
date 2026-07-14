SHELL := /bin/sh

MODULE_DIRS := $(shell find modules -mindepth 2 -maxdepth 4 -type f -name "main.tf" -exec dirname {} \;)

.PHONY: fmt validate test policy docs

fmt:
	terraform fmt -recursive .

validate:
	sh ./scripts/iac.sh validate

test:
	sh ./scripts/iac.sh test

policy:
	sh ./scripts/policy.sh

docs:
	sh ./scripts/docs.sh
