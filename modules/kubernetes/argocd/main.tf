# Static frontend IP for the GCE Ingress. Only created when the caller does not supply a
# pre-reserved address. Deletion is blocked so losing it cannot silently change the IP.
resource "google_compute_global_address" "argocd" {
  count = var.enabled && var.ingress.enabled && var.frontend.create_global_address ? 1 : 0

  name         = local.global_address_name
  project      = var.project
  description  = "Argo CD GCE Ingress frontend (${var.environment})"
  address_type = "EXTERNAL"
  ip_version   = "IPV4"

  # PREVENT by default: losing this address changes the IP behind a live DNS record.
  #
  # It is a caller setting rather than a constant because PREVENT also blocks the documented
  # `enabled = false` removal path — count drops to zero, Terraform plans a destroy, and PREVENT
  # fails the apply. Removing an address this module created is therefore two applies: set
  # DELETE and apply so the new policy reaches state, then set enabled = false. The provider
  # reads the policy from state, not from config, so it cannot be relaxed in the same run that
  # removes the resource.
  deletion_policy = var.frontend.address_deletion_policy
}

# Google-managed certificate. Provisions only after DNS resolves to the frontend IP.
# Unused when certificate_mode is "secret".
resource "google_compute_managed_ssl_certificate" "argocd" {
  count = var.enabled && var.ingress.enabled && var.frontend.certificate_mode == "managed" ? 1 : 0

  name    = local.certificate_name
  project = var.project

  managed {
    domains = [var.hostname]
  }

  lifecycle {
    create_before_destroy = true
  }
}

# TLS material for the Ingress, assembled from Secret Manager. Used when certificate_mode
# is "secret", which serves HTTPS immediately rather than waiting on DNS.
resource "kubernetes_secret_v1" "server_ingress_tls" {
  count = local.uses_secret_certificate ? 1 : 0

  metadata {
    name      = local.tls_secret_name
    namespace = var.namespace
  }

  type = "kubernetes.io/tls"

  data = {
    "tls.crt" = local.certificate_chain
    "tls.key" = data.google_secret_manager_secret_version.tls_private_key[0].secret_data
  }

  depends_on = [kubernetes_namespace_v1.argocd]
}

# The same certificate, materialised into other namespaces so their Ingresses can use it.
# An Ingress can only reference a Secret in its own namespace.
resource "kubernetes_namespace_v1" "additional_tls" {
  for_each = local.uses_secret_certificate ? {
    for ns, cfg in var.additional_tls_secrets : ns => cfg if cfg.create_namespace
  } : {}

  metadata {
    name = each.key
  }

  lifecycle {
    # Whatever deploys into this namespace may label or annotate it; do not fight that.
    ignore_changes = [metadata[0].labels, metadata[0].annotations]
  }
}

resource "kubernetes_secret_v1" "additional_ingress_tls" {
  for_each = local.uses_secret_certificate ? var.additional_tls_secrets : {}

  metadata {
    name      = each.value.secret_name
    namespace = each.key
  }

  type = "kubernetes.io/tls"

  data = {
    "tls.crt" = local.certificate_chain
    "tls.key" = data.google_secret_manager_secret_version.tls_private_key[0].secret_data
  }

  depends_on = [kubernetes_namespace_v1.additional_tls]
}

# Opaque credentials for workloads Argo CD deploys. Argo CD renders manifests from git and has
# no path to Secret Manager; Terraform does, so it hands the value over through the cluster
# rather than through the repository.
#
# No namespace is created here on purpose -- see the variable's documentation. The namespace is
# owned by whatever syncs the workload into it.
resource "kubernetes_secret_v1" "additional" {
  for_each = var.enabled ? var.additional_secrets : {}

  metadata {
    name      = each.value.secret_name
    namespace = each.value.namespace
  }

  type = "Opaque"

  data = {
    for key in keys(each.value.data) :
    key => data.google_secret_manager_secret_version.additional["${each.key}/${key}"].secret_data
  }

  depends_on = [kubernetes_namespace_v1.additional_tls]
}

# Target namespace. Skipped when the caller manages it elsewhere.
resource "kubernetes_namespace_v1" "argocd" {
  count = var.enabled && var.create_namespace ? 1 : 0

  metadata {
    name   = var.namespace
    labels = var.namespace_labels
  }
}

# The Argo CD Helm release. Wraps the shared helm-release module rather than declaring a
# helm provider of its own.
module "release" {
  source = "../helm-release"

  create = var.enabled

  release_name  = var.release_name
  namespace     = var.namespace
  repository    = var.chart_repository
  chart         = "argo-cd"
  chart_version = var.chart_version

  timeout_seconds = var.timeout_seconds
  atomic          = var.atomic
  cleanup_on_fail = var.cleanup_on_fail

  values_yaml = [
    yamlencode(local.chart_values),
    local.sensitive_values_yaml,
    var.values_yaml,
  ]

  depends_on = [
    kubernetes_namespace_v1.argocd,
    kubernetes_secret_v1.server_ingress_tls,
    google_compute_global_address.argocd,
    google_compute_managed_ssl_certificate.argocd,
  ]
}
