# Next Steps

## Immediate

1. Harden module input contracts.
- Add stricter variable validation rules for Kubernetes module inputs.
- Add non-empty and format checks for Helm chart metadata.

2. Tune CI scope with path-based triggers.
- Validate workflow runs only on Terraform/module/tooling changes.
- Security workflow runs only when IaC and policy files change.
- Docs workflow runs only for docs/module changes.

3. Establish release process.
- Add a tag-driven release workflow.
- Add changelog generation and release notes template.

## Execution Checklist

- Run `make fmt`
- Run `make validate`
- Run `make test`
- Run `make policy`
- Open PR and verify workflow matrix behavior.
