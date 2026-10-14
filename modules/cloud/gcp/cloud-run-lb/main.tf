# --- Backends -------------------------------------------------------------------

resource "google_compute_region_network_endpoint_group" "serverless" {
  for_each = var.backends

  project               = var.project_id
  name                  = "${var.name}-${each.key}-neg"
  region                = coalesce(each.value.region, var.region)
  network_endpoint_type = "SERVERLESS"

  cloud_run {
    service = each.value.service_name
  }
}

# Serverless NEGs do not support health checks or timeout_sec, so neither is set.
resource "google_compute_backend_service" "this" {
  for_each = var.backends

  project               = var.project_id
  name                  = "${var.name}-${each.key}-be"
  load_balancing_scheme = "EXTERNAL_MANAGED"
  protocol              = "HTTPS"
  enable_cdn            = each.value.enable_cdn
  security_policy       = each.value.security_policy

  backend {
    group = google_compute_region_network_endpoint_group.serverless[each.key].id
  }

  log_config {
    enable      = true
    sample_rate = each.value.log_sample_rate
  }

  dynamic "iap" {
    for_each = each.value.enable_iap ? [1] : []
    content {
      enabled = true
    }
  }
}

resource "google_compute_url_map" "this" {
  project         = var.project_id
  name            = "${var.name}-urlmap"
  default_service = google_compute_backend_service.this[local.default_backend].id

  dynamic "host_rule" {
    for_each = var.host_rules
    content {
      hosts        = host_rule.value.hosts
      path_matcher = "pm-${host_rule.key}"
    }
  }

  dynamic "path_matcher" {
    for_each = var.host_rules
    content {
      name            = "pm-${path_matcher.key}"
      default_service = google_compute_backend_service.this[path_matcher.value.backend].id

      dynamic "path_rule" {
        for_each = path_matcher.value.path_rules
        content {
          paths   = path_rule.value.paths
          service = google_compute_backend_service.this[path_rule.value.backend].id
        }
      }
    }
  }
}

# --- Frontend address -----------------------------------------------------------

data "google_compute_global_address" "existing" {
  count = local.enable_existing_address ? 1 : 0

  project = var.project_id
  name    = var.address_name
}

resource "google_compute_global_address" "this" {
  count = local.create_address ? 1 : 0

  project      = var.project_id
  name         = "${var.name}-ip"
  address_type = "EXTERNAL"
  ip_version   = "IPV4"
  labels       = var.labels
}

# --- HTTPS (enable_ssl = true) --------------------------------------------------

# Certificates uploaded outside Terraform (e.g. by a pipeline), looked up by name so the
# private key never reaches state.
data "google_compute_ssl_certificate" "existing" {
  for_each = var.enable_ssl ? toset(var.ssl_certificate_names) : toset([])

  project = var.project_id
  name    = each.value
}

resource "google_compute_ssl_certificate" "custom" {
  count = local.enable_custom_ssl_certificate ? 1 : 0

  project     = var.project_id
  name_prefix = "${var.name}-cert-"
  certificate = var.ssl_certificate_pem.certificate
  private_key = var.ssl_certificate_pem.private_key

  # Certificates are immutable; rotating one must attach the new cert to the proxy
  # before the old one is deleted.
  lifecycle {
    create_before_destroy = true
  }
}

resource "google_compute_ssl_policy" "this" {
  count = local.enable_ssl_policy ? 1 : 0

  project         = var.project_id
  name            = "${var.name}-ssl-policy"
  min_tls_version = var.min_tls_version
  profile         = var.ssl_profile
}

resource "google_compute_target_https_proxy" "this" {
  count = var.enable_ssl ? 1 : 0

  project          = var.project_id
  name             = "${var.name}-https-proxy"
  url_map          = google_compute_url_map.this.id
  ssl_certificates = local.ssl_certificate_ids
  ssl_policy       = local.ssl_policy_id
}

resource "google_compute_global_forwarding_rule" "https" {
  count = var.enable_ssl ? 1 : 0

  project               = var.project_id
  name                  = "${var.name}-https"
  load_balancing_scheme = "EXTERNAL_MANAGED"
  ip_protocol           = "TCP"
  port_range            = "443"
  ip_address            = local.ip_address
  target                = google_compute_target_https_proxy.this[0].id
  labels                = var.labels
}

# --- HTTP on port 80: serves traffic when SSL is off, redirects when it is on ---

resource "google_compute_url_map" "http_redirect" {
  count = local.enable_http_redirect ? 1 : 0

  project = var.project_id
  name    = "${var.name}-http-redirect"

  default_url_redirect {
    https_redirect         = true
    redirect_response_code = "MOVED_PERMANENTLY_DEFAULT"
    strip_query            = false
  }
}

resource "google_compute_target_http_proxy" "this" {
  count = local.enable_serve_http ? 1 : 0

  project = var.project_id
  name    = "${var.name}-http-proxy"
  url_map = var.enable_ssl ? google_compute_url_map.http_redirect[0].id : google_compute_url_map.this.id
}

resource "google_compute_global_forwarding_rule" "http" {
  count = local.enable_serve_http ? 1 : 0

  project               = var.project_id
  name                  = "${var.name}-http"
  load_balancing_scheme = "EXTERNAL_MANAGED"
  ip_protocol           = "TCP"
  port_range            = "80"
  ip_address            = local.ip_address
  target                = google_compute_target_http_proxy.this[0].id
  labels                = var.labels
}
