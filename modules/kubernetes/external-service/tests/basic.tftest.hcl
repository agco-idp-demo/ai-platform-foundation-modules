# Contract tests for the external-service module.
#
# mock_provider is required: the Validate workflow has no cluster credentials.

mock_provider "kubernetes" {}

variables {
  namespace = "monitoring"
  services = {
    mgmt-prometheus   = { address = "10.0.0.10", port = 9090 }
    mgmt-loki-gateway = { address = "10.0.0.11", port = 80, target_port = 8080 }
  }
}

run "service_and_slice_per_entry" {
  command = plan

  assert {
    condition     = length(kubernetes_service_v1.service) == 2 && length(kubernetes_endpoint_slice_v1.endpoints) == 2
    error_message = "One Service and one EndpointSlice per entry."
  }

  assert {
    condition     = kubernetes_endpoint_slice_v1.endpoints["mgmt-prometheus"].endpoint[0].addresses[0] == "10.0.0.10"
    error_message = "The EndpointSlice must carry the given address."
  }

  assert {
    condition     = tostring(kubernetes_endpoint_slice_v1.endpoints["mgmt-loki-gateway"].port[0].port) == "8080"
    error_message = "The EndpointSlice port must be target_port."
  }

  assert {
    condition     = kubernetes_service_v1.service["mgmt-prometheus"].spec[0].port[0].target_port == "9090"
    error_message = "target_port must default to port."
  }

  assert {
    condition     = output.hostnames["mgmt-prometheus"] == "mgmt-prometheus.monitoring.svc.cluster.local"
    error_message = "Hostnames must be the cluster DNS names."
  }
}

run "invalid_address_rejected" {
  command = plan

  variables {
    services = { bad = { address = "not-an-ip", port = 80 } }
  }

  expect_failures = [var.services]
}

run "invalid_port_rejected" {
  command = plan

  variables {
    services = { bad = { address = "10.0.0.1", port = 70000 } }
  }

  expect_failures = [var.services]
}

run "empty_map_rejected" {
  command = plan

  variables {
    services = {}
  }

  expect_failures = [var.services]
}
