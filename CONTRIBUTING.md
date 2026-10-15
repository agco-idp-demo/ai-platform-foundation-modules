# Contributing

## Development Workflow

1. Create a branch from `main`.
2. Add or update module code and docs.
3. Add or update `terraform test` coverage.
4. Run all local checks before opening a PR.

## Required Local Checks

- `make fmt`
- `make validate`
- `make test`
- `make policy`

## Pull Request Requirements

- Module docs are updated.
- `docs/examples` usage is updated when module interfaces change.
- New modules include baseline tests and policy clean output.
- CI workflows pass.
- PR title follows Conventional Commits (`type(scope)!: summary`, for example `feat(gcp): add cloud run module`). PRs are squash-merged and release-please derives versions from the title; the `pr-title` check enforces it.
