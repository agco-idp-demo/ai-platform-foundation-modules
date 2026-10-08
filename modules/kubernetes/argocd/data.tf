# Reads back the Ingress the chart creates, to expose the assigned load balancer IP as an
# output. Depends on the release so it is read after the object exists.
data "kubernetes_ingress_v1" "argocd" {
  count = var.enabled && var.ingress.enabled ? 1 : 0

  metadata {
    name      = local.server_fullname
    namespace = var.namespace
  }

  depends_on = [module.release]
}

# Looks up an address reserved outside Terraform. Looking it up rather than referencing the
# name means a wrong name fails at plan instead of producing an Ingress with no IP.
data "google_compute_global_address" "argocd" {
  count = var.enabled && var.ingress.enabled && !var.frontend.create_global_address && var.frontend.global_address_name != null ? 1 : 0

  name    = var.frontend.global_address_name
  project = var.project
}

# Server certificate, CA chain and private key for the Ingress TLS secret.
data "google_secret_manager_secret_version" "tls_certificate" {
  count = local.uses_secret_certificate ? 1 : 0

  project = coalesce(var.certificate_secret_manager.project, var.project)
  secret  = var.certificate_secret_manager.certificate_secret
  version = var.certificate_secret_manager.version
}

data "google_secret_manager_secret_version" "tls_ca" {
  count = local.uses_secret_certificate && try(var.certificate_secret_manager.ca_secret != null, false) ? 1 : 0

  project = coalesce(var.certificate_secret_manager.project, var.project)
  secret  = var.certificate_secret_manager.ca_secret
  version = var.certificate_secret_manager.version
}

data "google_secret_manager_secret_version" "tls_private_key" {
  count = local.uses_secret_certificate ? 1 : 0

  project = coalesce(var.certificate_secret_manager.project, var.project)
  secret  = var.certificate_secret_manager.private_key_secret
  version = var.certificate_secret_manager.version
}

# OIDC client secret. Read here so the value reaches argocd-secret without appearing in a
# terragrunt unit or a plan diff.
# GitHub App private key for repository access. Read here so the key reaches argocd-secret without
# appearing in a terragrunt unit or a plan diff.
data "google_secret_manager_secret_version" "github_app_private_key" {
  count = var.enabled && var.repository_credentials_secret != null ? 1 : 0

  project = coalesce(var.repository_credentials_secret.secret_project, var.project)
  secret  = var.repository_credentials_secret.private_key_secret
  version = var.repository_credentials_secret.secret_version
}

data "google_secret_manager_secret_version" "sso_client_secret" {
  count = var.enabled && var.sso != null ? 1 : 0

  project = coalesce(var.sso.secret_project, var.project)
  secret  = var.sso.client_secret_secret
  version = var.sso.secret_version
}

# Credentials for workloads Argo CD deploys but cannot fetch for itself. One instance per key
# across every entry in additional_secrets; see local.additional_secret_versions for the
# flattening. Gated on var.enabled so a torn-down environment reads nothing.
data "google_secret_manager_secret_version" "additional" {
  for_each = var.enabled ? local.additional_secret_versions : {}

  project = each.value.project
  secret  = each.value.name
  version = each.value.version
}
