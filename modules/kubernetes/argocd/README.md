# Argo CD

Installs the [argo-cd](https://github.com/argoproj/argo-helm) Helm chart, its namespace, and
optionally a GCE Ingress frontend.

Pinned to chart `10.4.0` (app `v3.5.1`, redis-ha `4.38.0`). Requires Kubernetes 1.25 or later.

<!-- BEGIN_TF_DOCS -->
<!-- END_TF_DOCS -->

## Creates

| Resource | When |
|---|---|
| `kubernetes_namespace_v1.argocd` | `create_namespace` is true (default) |
| `module.release` | always, unless `enabled` is false |
| `google_compute_global_address.argocd` | `ingress.enabled` and `frontend.create_global_address` |
| `google_compute_managed_ssl_certificate.argocd` | `ingress.enabled` and `certificate_mode = "managed"` |
| `kubernetes_secret_v1.server_ingress_tls` | `ingress.enabled` and `certificate_mode = "secret"` |
| `kubernetes_secret_v1.additional_ingress_tls` | one per entry in `additional_tls_secrets`, when `certificate_mode = "secret"` |
| `kubernetes_secret_v1.additional` | one per entry in `additional_secrets` |

## Usage

Minimal. No ingress; reach the UI with
`kubectl -n argocd port-forward svc/argocd-server 8080:443`.

```hcl
module "argocd" {
  source = "git::https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules.git//modules/kubernetes/argocd?ref=<tag>"

  project     = "prj-p-ai-platform-w5vv"
  environment = "prd"
}
```

With an ingress, a pre-reserved address and a certificate from Secret Manager:

```hcl
module "argocd" {
  source = "git::https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules.git//modules/kubernetes/argocd?ref=<tag>"

  project           = "prj-p-ai-platform-w5vv"
  environment       = "prd"
  hostname          = "argocd.example.com"
  high_availability = true

  ingress = {
    enabled = true
  }

  frontend = {
    create_global_address = false
    global_address_name   = "argocd-prd-ip"
    certificate_mode      = "secret"
  }

  certificate_secret_manager = {
    certificate_secret = "wildcard-crt-pubkey"
    ca_secret          = "wildcard-ca"
    private_key_secret = "wildcard-pvtkey"
  }

  node_selector = { "kubernetes.io/os" = "linux", node_role = "platform" }
  tolerations   = [{ key = "workload", value = "platform", effect = "NoSchedule" }]
}
```

## Inputs

`project` and `environment` are the only required inputs. Every other variable has a default;
see the generated table above, or `variables.tf`, where each description states the allowed values
and effect.

The ones most callers set: `project`, `hostname`, `high_availability`, `ingress`, `frontend`,
`certificate_secret_manager`, `sso`, `rbac`, `node_selector`, `tolerations`, `managed_clusters`.

## Outputs

`namespace`, `release_name`, `chart`, `server_service_name`, `hostname`, `url`, `global_address`,
`global_address_name`, `ingress_ip`, `ip_is_ephemeral`, `certificate_name`, `certificate_mode`,
`tls_secret_name`, `high_availability`, `workload_identity_service_account`,
`values_yaml_effective`.

## Notes

- **Ingress order.** Reserve the address, create the DNS record from `global_address`, confirm it
  resolves, then enable the ingress. With a Secret Manager certificate the ingress may be enabled
  first, but the backend is unhealthy until DNS resolves.
- **Force new.** Changing `hostname`, `namespace` or `release_name` replaces the release.
- **CRDs are kept.** `crds.keep` is true, so `terraform destroy` and `enabled = false` leave the
  three `argoproj.io` CRDs behind. Re-enabling with the same `release_name` and `namespace`
  re-adopts them.
- **Secret Manager access.** `certificate_secret_manager` and `sso` read secrets at plan time. The
  caller's service account needs `roles/secretmanager.secretAccessor`.
- **Admin password.** `bcrypt()` is not deterministic in HCL, so generate the hash out of band and
  pass `admin_password_bcrypt`, or let the chart generate `argocd-initial-admin-secret`.

## Testing

```bash
terraform -chdir=modules/kubernetes/argocd init -backend=false
terraform -chdir=modules/kubernetes/argocd test
```

Tests use `mock_provider`, so no cloud credentials are required.
