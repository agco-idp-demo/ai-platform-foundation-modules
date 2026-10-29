# Contract tests for the internal-load-balancer module.
#
# mock_provider is required: the Validate workflow has no cluster credentials.

mock_provider "kubernetes" {}

variables {
  namespace = "monitoring"
  services = {
    prometheus-internal = {
      address  = "10.0.0.10"
      selector = { "app.kubernetes.io/name" = "prometheus" }
      port     = 9090
    }
    loki-gateway-internal = {
      address     = "10.0.0.11"
      selector    = { "app.kubernetes.io/component" = "gateway" }
      port        = 80
      target_port = "http"
    }
  }
}

run "internal_load_balancer_on_reserved_address" {
  command = plan

  assert {
    condition     = kubernetes_service_v1.service["prometheus-internal"].metadata[0].annotations["networking.gke.io/load-balancer-type"] == "Internal"
    error_message = "Services must be internal load balancers."
  }

  assert {
    condition     = kubernetes_service_v1.service["prometheus-internal"].spec[0].load_balancer_ip == "10.0.0.10"
    error_message = "The Service must use the given address."
  }

  assert {
    condition     = kubernetes_service_v1.service["prometheus-internal"].spec[0].external_traffic_policy == "Local"
    error_message = "externalTrafficPolicy must be Local."
  }

  assert {
    condition     = kubernetes_service_v1.service["prometheus-internal"].spec[0].port[0].target_port == "9090"
    error_message = "target_port must default to port."
  }

  assert {
    condition     = kubernetes_service_v1.service["loki-gateway-internal"].spec[0].port[0].target_port == "http"
    error_message = "A named target_port must be passed through."
  }
}

run "invalid_address_rejected" {
  command = plan

  variables {
    services = { bad = { address = "nope", selector = { a = "b" }, port = 80 } }
  }

  expect_failures = [var.services]
}

run "empty_selector_rejected" {
  command = plan

  variables {
    services = { bad = { address = "10.0.0.1", selector = {}, port = 80 } }
  }

  expect_failures = [var.services]
}
