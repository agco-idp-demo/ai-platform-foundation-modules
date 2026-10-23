# Module Authoring Guide

## Required Files

Each module must include:

- `main.tf`
- `_variables.tf`
- `_outputs.tf`
- `_versions.tf`
- `README.md`
- `tests/*.tftest.hcl`

Primitive files (`_locals.tf`, `_variables.tf`, `_outputs.tf`, `_versions.tf`) start with `_` so they
sort apart from the resource files. `main.tf` keeps its name: CI discovers modules by it. Older
modules still use the unprefixed names.

## Interface Conventions

- Keep variable names provider-neutral where possible.
- Expose only stable outputs required by consumers.
- Pin provider versions in `_versions.tf`.
- Add validation rules for required inputs.

## Documentation

- Document every input and output.
- Include at least one `docs/examples` usage reference.
