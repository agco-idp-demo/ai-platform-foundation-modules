# Infrastructure Testing Strategy

## Test Layers

1. `terraform test` contract tests in each module under `tests/`.
2. Static analysis checks: `tflint`, `trivy` (config scan), and `checkov`.
3. Integration examples in `docs/examples` for manual and CI smoke validation.

## TDD Workflow

1. Add or update module interface.
2. Write failing `tests/*.tftest.hcl` assertions.
3. Implement module changes.
4. Run `make test` and `make policy`.

## CI Expectations

- CI runs on every pull request, including docs-only changes, so the required `ci-success` check always reports.
- Validate and test are scoped to the modules changed in the pull request.
- Changes to shared tooling (`scripts/`, `tests/`, `Makefile`, `.tflint.hcl`, `.checkov.yaml`, `trivy.yaml`, `.github/workflows/ci.yml`) trigger a full run across all modules.
- Format, tflint, trivy, and checkov always run regardless of scope.
- Pull requests must pass format, validate, test, and policy checks.
- Kubernetes module integration should be run against ephemeral clusters in dedicated jobs when credentials are available.
