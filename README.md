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
- `_variables.tf`
- `_outputs.tf`
- `_versions.tf`
- `README.md`
- `tests/*.tftest.hcl`

See `docs/module-authoring.md` and `docs/testing-strategy.md`.

## Examples

All examples are kept under `docs/examples`:

- `docs/examples/cloud/aws`
- `docs/examples/cloud/azure`
- `docs/examples/cloud/gcp`
- `docs/examples/kubernetes/helm-nginx`

## Versioning and releases

Pin a released tag rather than `main`:

```hcl
source = "git::https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules.git//modules/<path>?ref=vX.Y.Z"
```

Versions come from Conventional Commit PR titles, because PRs are squash-merged: `feat` bumps the minor version, `fix` bumps the patch version, and `!` marks a breaking change (which bumps the minor version while the repo is pre-1.0).

release-please keeps a release PR open on `main`. Merging it creates the tag, the GitHub Release and the `CHANGELOG.md` entry.

## Contributing

See `CONTRIBUTING.md` for contribution workflow and quality gates.
