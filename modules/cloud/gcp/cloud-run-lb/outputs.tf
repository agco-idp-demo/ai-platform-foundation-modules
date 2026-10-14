output "ip_address" {
  description = "Public IPv4 address of the load balancer. Point the DNS A record here."
  value       = local.ip_address
}

output "ssl_enabled" {
  description = "Whether the load balancer serves HTTPS."
  value       = var.enable_ssl
}

output "url" {
  description = "Base URL of the load balancer by IP, with the scheme it serves."
  value       = "${var.enable_ssl ? "https" : "http"}://${local.ip_address}"
}

output "url_map_id" {
  description = "ID of the URL map that routes to the Cloud Run backends."
  value       = google_compute_url_map.this.id
}

output "http_proxy_id" {
  description = "ID of the HTTP proxy on port 80, or null when port 80 is not served."
  value       = one(google_compute_target_http_proxy.this[*].id)
}

output "https_proxy_id" {
  description = "ID of the HTTPS proxy, or null when enable_ssl is false."
  value       = one(google_compute_target_https_proxy.this[*].id)
}

output "backend_service_ids" {
  description = "Backend service IDs keyed like var.backends."
  value       = { for k, v in google_compute_backend_service.this : k => v.id }
}

output "neg_ids" {
  description = "Serverless NEG IDs keyed like var.backends."
  value       = { for k, v in google_compute_region_network_endpoint_group.serverless : k => v.id }
}

output "ssl_certificate_self_links" {
  description = "Certificates attached to the HTTPS proxy. Empty when enable_ssl is false."
  value       = local.ssl_certificate_ids
}

output "ssl_policy_self_link" {
  description = "SSL policy attached to the HTTPS proxy, or null when enable_ssl is false."
  value       = local.ssl_policy_id
}
