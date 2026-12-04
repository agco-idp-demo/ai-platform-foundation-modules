# Contract tests for the compute_address module.
#
# mock_provider is required: the Validate workflow has no GCP credentials, so a real provider
# would fail to configure.

mock_provider "google" {}

variables {
  project_id = "test-project"
  subnetwork = "https://www.googleapis.com/compute/v1/projects/host-project/regions/europe-west3/subnetworks/test-subnet"
  addresses = {
    prometheus-internal = { description = "Prometheus remote write." }
    loki-internal       = { address = "10.0.0.10" }
  }
}

run "internal_addresses_in_subnet" {
  command = plan

  assert {
    condition     = length(module.address) == 2
    error_message = "One Google module instance per address."
  }

  assert {
    condition     = module.address["prometheus-internal"].names[0] == "prometheus-internal"
    error_message = "The map key must be the address name."
  }
}

run "pinned_address_is_kept" {
  command = plan

  assert {
    condition     = output.addresses["loki-internal"] == "10.0.0.10"
    error_message = "A pinned address must be passed through."
  }
}

run "internal_needs_subnet_self_link" {
  command = plan

  variables {
    subnetwork = "test-subnet"
  }

  expect_failures = [var.subnetwork]
}

run "global_only_external" {
  command = plan

  variables {
    global = true
  }

  expect_failures = [var.global]
}

run "global_external" {
  command = plan

  variables {
    address_type = "EXTERNAL"
    global       = true
    subnetwork   = ""
    addresses    = { grafana = {} }
  }

  assert {
    condition     = length(module.address["grafana"].names) == 1
    error_message = "A global external address must be planned."
  }
}

run "invalid_name_rejected" {
  command = plan

  variables {
    addresses = { Bad_Name = {} }
  }

  expect_failures = [var.addresses]
}

run "empty_map_rejected" {
  command = plan

  variables {
    addresses = {}
  }

  expect_failures = [var.addresses]
}
