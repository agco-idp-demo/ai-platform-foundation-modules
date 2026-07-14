# Terraform Version and Workflow

- Supported Terraform version: `>= 1.9.0`.
- Use remote backends in environment-specific root configurations, not inside reusable modules.
- Run local checks with:
  - `make fmt`
  - `make validate`
  - `make test`
  - `make policy`
