# Module Authoring Guide

## Required Files

Each module must include:

- `main.tf`
- `variables.tf`
- `outputs.tf`
- `versions.tf`
- `README.md`
- `tests/*.tftest.hcl`

## Interface Conventions

- Keep variable names provider-neutral where possible.
- Expose only stable outputs required by consumers.
- Pin provider versions in `versions.tf`.
- Add validation rules for required inputs.

## Documentation

- Document every input and output.
- Include at least one `docs/examples` usage reference.
