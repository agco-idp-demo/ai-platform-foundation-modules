locals {
  default_backend         = coalesce(var.default_backend, sort(keys(var.backends))[0])
  enable_existing_address = var.address_name != null
  create_address          = var.create_address && !local.enable_existing_address
  ip_address = (
    local.enable_existing_address ? data.google_compute_global_address.existing[0].address :
    local.create_address ? google_compute_global_address.this[0].address :
    var.address
  )

  # Port 80 is needed either to serve traffic (SSL off) or to redirect it (SSL on).
  enable_serve_http    = !var.enable_ssl || var.http_redirect
  enable_http_redirect = var.enable_ssl && var.http_redirect

  # The null check is not secret, but it inherits the variable's sensitivity and
  # count rejects sensitive values.
  enable_custom_ssl_certificate = var.enable_ssl && nonsensitive(var.ssl_certificate_pem != null)
  enable_ssl_policy             = var.enable_ssl && var.ssl_policy == null

  ssl_certificate_ids = var.enable_ssl ? concat(
    var.ssl_certificates,
    [for n in var.ssl_certificate_names : data.google_compute_ssl_certificate.existing[n].self_link],
    google_compute_ssl_certificate.custom[*].self_link,
  ) : []
  ssl_policy_id = var.enable_ssl ? (var.ssl_policy != null ? var.ssl_policy : one(google_compute_ssl_policy.this[*].self_link)) : null
}
