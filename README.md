# AI Platform Foundation Modules

Terraform module repository for AI Platform baseline building blocks across AWS, Azure, and GCP, with Kubernetes Helm deployment support.

## Goals

- Multicloud module catalog with provider-specific namespaces.
- Terraform-first workflows for local development and CI.
- Kubernetes and Helm reusable modules.
- Infrastructure TDD with `terraform test` plus policy checks.
- Strong documentation and runnable usage examples in `docs/examples`.

## Repository Layout

```text
.github/workflows/        CI quality gates
modules/                  Reusable terraform modules
  cloud/aws/              AWS module namespace
  cloud/azure/            Azure module namespace
  cloud/gcp/              GCP module namespace
  kubernetes/             Kubernetes and Helm modules
docs/                     Architecture and authoring docs
  examples/               Consumer-facing usage examples
tests/policies/           Shared policy scan configuration
scripts/                  Local command wrappers
```

## Quick Start

1. Install Terraform >= 1.9.
2. Run `make fmt`.
3. Run `make validate`.
4. Run `make test`.
5. Run `make policy`.

## Module Authoring Standard

Each module should include:

- `main.tf`
- `variables.tf`
- `outputs.tf`
- `versions.tf`
- `README.md`
- `tests/*.tftest.hcl`

See `docs/module-authoring.md` and `docs/testing-strategy.md`.

## Examples

All examples are kept under `docs/examples`:

- `docs/examples/cloud/aws`
- `docs/examples/cloud/azure`
- `docs/examples/cloud/gcp`
- `docs/examples/kubernetes/helm-nginx`

## Contributing

See `CONTRIBUTING.md` for contribution workflow and quality gates.
