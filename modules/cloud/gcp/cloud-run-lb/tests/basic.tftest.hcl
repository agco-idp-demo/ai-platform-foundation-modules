# Contract tests for the cloud-run-lb module.
#
# mock_provider is required: the Validate workflow has no GCP credentials, so a real
# provider would fail to configure. Runs that compare resource IDs use apply, because
# the mock only fills computed attributes on apply; with a mock nothing is created.

mock_provider "google" {}

variables {
  project_id = "test-project"
  name       = "vizion"
  region     = "europe-west3"
  # The module defaults to false, but without an address var.address validation fails.
  create_address = true
  backends = {
    app = { service_name = "vizion-app" }
  }
}

# The state the module is used in until the certificate can be uploaded: no cert
# inputs at all, plain HTTP on port 80 straight to the backends.
run "ssl_disabled_by_default" {
  command = apply

  assert {
    condition = (
      length(google_compute_ssl_certificate.custom) == 0 &&
      length(google_compute_ssl_policy.this) == 0 &&
      length(google_compute_target_https_proxy.this) == 0 &&
      length(google_compute_global_forwarding_rule.https) == 0 &&
      length(google_compute_url_map.http_redirect) == 0
    )
    error_message = "With enable_ssl = false no TLS resource may be created."
  }

  assert {
    condition     = google_compute_target_http_proxy.this[0].url_map == google_compute_url_map.this.id
    error_message = "With SSL off the HTTP proxy must serve the backend URL map, not a redirect."
  }

  assert {
    condition     = google_compute_global_forwarding_rule.http[0].port_range == "80"
    error_message = "With SSL off the load balancer must listen on port 80."
  }

  assert {
    condition     = startswith(output.url, "http://")
    error_message = "url must use http:// when SSL is off."
  }
}

# Cert inputs may be filled in ahead of time; they must not take effect until the flag flips.
run "ssl_disabled_ignores_cert_inputs" {
  command = plan

  variables {
    ssl_certificate_pem = {
      certificate = "-----BEGIN CERTIFICATE-----\nMIIB\n-----END CERTIFICATE-----"
      private_key = "-----BEGIN PRIVATE KEY-----\nMIIE\n-----END PRIVATE KEY-----"
    }
  }

  assert {
    condition     = length(google_compute_ssl_certificate.custom) == 0
    error_message = "ssl_certificate_pem must be ignored while enable_ssl is false."
  }
}

run "pem_creates_certificate" {
  command = apply

  variables {
    enable_ssl = true
    ssl_certificate_pem = {
      certificate = "-----BEGIN CERTIFICATE-----\nMIIB\n-----END CERTIFICATE-----"
      private_key = "-----BEGIN PRIVATE KEY-----\nMIIE\n-----END PRIVATE KEY-----"
    }
  }

  assert {
    condition     = length(google_compute_ssl_certificate.custom) == 1
    error_message = "A PEM certificate must be created when enable_ssl is true."
  }

  assert {
    condition     = google_compute_target_https_proxy.this[0].ssl_certificates == tolist([google_compute_ssl_certificate.custom[0].self_link])
    error_message = "The created certificate must be attached to the HTTPS proxy."
  }

  assert {
    condition     = google_compute_global_forwarding_rule.https[0].ip_address == google_compute_global_forwarding_rule.http[0].ip_address
    error_message = "HTTP and HTTPS must share one IP address."
  }

  assert {
    condition     = startswith(output.url, "https://")
    error_message = "url must use https:// when SSL is on."
  }
}

run "existing_certificate_only" {
  command = plan

  variables {
    enable_ssl       = true
    ssl_certificates = ["projects/test-project/global/sslCertificates/existing"]
  }

  assert {
    condition     = length(google_compute_ssl_certificate.custom) == 0
    error_message = "No certificate may be created when only self links are given."
  }

  assert {
    condition     = google_compute_target_https_proxy.this[0].ssl_certificates == tolist(["projects/test-project/global/sslCertificates/existing"])
    error_message = "Existing certificates must be attached to the HTTPS proxy unchanged."
  }
}

run "certificate_name_is_looked_up" {
  command = plan

  variables {
    enable_ssl            = true
    ssl_certificate_names = ["vizion-test-cert"]
  }

  override_data {
    target = data.google_compute_ssl_certificate.existing["vizion-test-cert"]
    values = {
      self_link = "https://www.googleapis.com/compute/v1/projects/test-project/global/sslCertificates/vizion-test-cert"
    }
  }

  assert {
    condition     = data.google_compute_ssl_certificate.existing["vizion-test-cert"].name == "vizion-test-cert"
    error_message = "The certificate must be looked up by the given name."
  }

  assert {
    condition     = google_compute_target_https_proxy.this[0].ssl_certificates == tolist(["https://www.googleapis.com/compute/v1/projects/test-project/global/sslCertificates/vizion-test-cert"])
    error_message = "The looked-up certificate must be attached to the HTTPS proxy."
  }

  assert {
    condition     = length(google_compute_ssl_certificate.custom) == 0
    error_message = "No certificate may be created when only names are given."
  }
}

# The certificate may not exist yet; with SSL off the lookup must not run, or plan fails.
run "ssl_disabled_skips_certificate_lookup" {
  command = plan

  variables {
    ssl_certificate_names = ["vizion-test-cert"]
  }

  assert {
    condition     = length(data.google_compute_ssl_certificate.existing) == 0
    error_message = "ssl_certificate_names must not be looked up while enable_ssl is false."
  }
}

run "invalid_certificate_name_fails" {
  command = plan

  variables {
    enable_ssl            = true
    ssl_certificate_names = ["Invalid_Name"]
  }

  expect_failures = [var.ssl_certificate_names]
}

run "ssl_enabled_without_certificate_fails" {
  command = plan

  variables {
    enable_ssl = true
  }

  expect_failures = [var.ssl_certificates]
}

run "neg_targets_cloud_run" {
  command = plan

  assert {
    condition = (
      google_compute_region_network_endpoint_group.serverless["app"].network_endpoint_type == "SERVERLESS" &&
      google_compute_region_network_endpoint_group.serverless["app"].cloud_run[0].service == "vizion-app" &&
      google_compute_region_network_endpoint_group.serverless["app"].region == "europe-west3"
    )
    error_message = "The NEG must be a serverless NEG pointing at the Cloud Run service in var.region."
  }

  assert {
    condition     = google_compute_backend_service.this["app"].load_balancing_scheme == "EXTERNAL_MANAGED"
    error_message = "The backend must use the global external Application LB scheme."
  }
}

run "http_redirect_on_by_default_with_ssl" {
  command = apply

  variables {
    enable_ssl       = true
    ssl_certificates = ["projects/test-project/global/sslCertificates/existing"]
  }

  assert {
    condition     = google_compute_target_http_proxy.this[0].url_map == google_compute_url_map.http_redirect[0].id
    error_message = "With SSL on, port 80 must point at the redirect URL map."
  }

  assert {
    condition     = google_compute_url_map.http_redirect[0].default_url_redirect[0].https_redirect
    error_message = "The redirect URL map must redirect to HTTPS."
  }
}

run "http_redirect_disabled" {
  command = plan

  variables {
    enable_ssl       = true
    ssl_certificates = ["projects/test-project/global/sslCertificates/existing"]
    http_redirect    = false
  }

  assert {
    condition = (
      length(google_compute_url_map.http_redirect) == 0 &&
      length(google_compute_target_http_proxy.this) == 0 &&
      length(google_compute_global_forwarding_rule.http) == 0
    )
    error_message = "http_redirect = false with SSL on must leave port 80 closed."
  }
}

run "default_ssl_policy" {
  command = plan

  variables {
    enable_ssl       = true
    ssl_certificates = ["projects/test-project/global/sslCertificates/existing"]
  }

  assert {
    condition = (
      google_compute_ssl_policy.this[0].min_tls_version == "TLS_1_2" &&
      google_compute_ssl_policy.this[0].profile == "MODERN"
    )
    error_message = "The default SSL policy must be TLS 1.2 / MODERN."
  }
}

run "existing_ssl_policy_skips_creation" {
  command = plan

  variables {
    enable_ssl       = true
    ssl_certificates = ["projects/test-project/global/sslCertificates/existing"]
    ssl_policy       = "projects/test-project/global/sslPolicies/existing"
  }

  assert {
    condition     = length(google_compute_ssl_policy.this) == 0
    error_message = "No SSL policy may be created when ssl_policy is given."
  }

  assert {
    condition     = google_compute_target_https_proxy.this[0].ssl_policy == "projects/test-project/global/sslPolicies/existing"
    error_message = "The given SSL policy must be attached to the HTTPS proxy."
  }
}

run "invalid_default_backend_fails" {
  command = plan

  variables {
    default_backend = "missing"
  }

  expect_failures = [var.default_backend]
}

run "missing_address_fails" {
  command = plan

  variables {
    create_address = false
  }

  expect_failures = [var.address]
}

run "existing_address_name_skips_creation" {
  command = apply

  variables {
    address_name = "vizion-static-ip"
  }

  assert {
    condition     = length(google_compute_global_address.this) == 0
    error_message = "No address may be created when address_name is given."
  }

  assert {
    condition     = google_compute_global_forwarding_rule.http[0].ip_address == data.google_compute_global_address.existing[0].address
    error_message = "The forwarding rule must use the IP of the named address."
  }
}

run "address_and_address_name_fails" {
  command = plan

  variables {
    address      = "203.0.113.10"
    address_name = "vizion-static-ip"
  }

  expect_failures = [var.address]
}
