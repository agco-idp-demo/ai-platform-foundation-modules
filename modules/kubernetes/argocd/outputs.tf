output "namespace" {
  description = "Namespace Argo CD is installed into."
  value       = var.namespace
}

output "release_name" {
  description = "Helm release name. Also the prefix of every rendered object name."
  value       = module.release.release_name
}

output "chart" {
  description = "Chart coordinates actually deployed: repository, name and pinned version."
  value       = module.release.chart
}

output "server_service_name" {
  description = <<-EOT
    Name of the argocd-server Service — what the BackendConfig annotation attaches to, and the
    port-forward target before ingress exists:
      kubectl -n <namespace> port-forward svc/<this> 8080:443

    Not backend_config_name: that input renames the BackendConfig, never the Service.
  EOT
  value       = local.server_fullname
}

output "global_address" {
  description = <<-EOT
    The RESERVED global IPv4 address — whether this module created it or looked up one reserved
    elsewhere. Null only when ingress is disabled or the address is ephemeral.

    Known at plan time, unlike `ingress_ip`, so this is the value to put in a DNS ticket before
    the load balancer exists.
  EOT
  value = try(
    google_compute_global_address.argocd[0].address,
    data.google_compute_global_address.argocd[0].address,
    null,
  )
}

output "ingress_ip" {
  description = <<-EOT
    **The value the DNS A record needs.** The address the load balancer actually holds, read
    back from the Ingress, so it is correct for a reserved address and an ephemeral one alike.

    Expect null on the FIRST apply: helm_release's wait covers pods, not the load balancer, and
    the Ingress carries no address for the first 5-10 minutes. It populates on the next run.

    ⚠ In ephemeral mode this address is not owned by anything. GKE releases it when the
    forwarding rule is deleted, so treat it as observed state, not as a stable fact.
  EOT
  value       = try(data.kubernetes_ingress_v1.argocd[0].status[0].load_balancer[0].ingress[0].ip, null)
}

output "ip_is_ephemeral" {
  description = <<-EOT
    True when the Ingress is running on a temporary address. A DNS record pointing at an
    ephemeral IP is valid only until the forwarding rule is next recreated.
  EOT
  value       = var.ingress.enabled && local.global_address_name == null
}

output "global_address_name" {
  description = "Name of the global address bound by the kubernetes.io/ingress.global-static-ip-name annotation. Null in ephemeral mode, where the annotation is not emitted."
  value       = var.ingress.enabled ? local.global_address_name : null
}

output "certificate_name" {
  description = "Name of the GCP SSL certificate bound by the ingress.gcp.kubernetes.io/pre-shared-cert annotation. Null outside the managed/pre_shared modes."
  value       = var.ingress.enabled ? local.certificate_name : null
}

output "tls_secret_name" {
  description = "Name of the kubernetes.io/tls Secret bound through the Ingress spec.tls. Null outside certificate_mode = \"secret\"."
  value       = local.tls_secret_name
}

output "certificate_mode" {
  description = "How TLS is terminated at the front end: managed, pre_shared, secret or none."
  value       = var.ingress.enabled ? var.frontend.certificate_mode : null
}

output "hostname" {
  description = "Hostname served, set as global.domain."
  value       = var.hostname
}

output "url" {
  description = <<-EOT
    Argo CD URL, or null until the ingress is enabled. Scheme follows whether a certificate is
    bound — with none, the front end serves plain HTTP and the redirect is off.
  EOT
  value = (
    var.ingress.enabled && var.hostname != null
    ? "${local.has_certificate ? "https" : "http"}://${var.hostname}"
    : null
  )
}

output "high_availability" {
  description = "Whether this instance runs in HA mode. Consumers use it to assert the node pool floor."
  value       = var.high_availability
}

output "workload_identity_service_account" {
  description = <<-EOT
    The GSA annotated onto the controller, server and repo-server KSAs. The IAM binding that
    makes it work is NOT created here — grant roles/iam.workloadIdentityUser to
    serviceAccount:<project>.svc.id.goog[<namespace>/argocd-application-controller] and the
    same for argocd-server and argocd-repo-server.
  EOT
  value       = var.gcp_service_account
}

output "values_yaml_effective" {
  description = <<-EOT
    The values document this module computed, before the sensitive document and values_yaml are
    merged over it. Exposed for review and for the contract tests — the point of assembling
    values with yamlencode rather than a template is that they stay readable in a plan.
  EOT
  value       = yamlencode(local.chart_values)
}
