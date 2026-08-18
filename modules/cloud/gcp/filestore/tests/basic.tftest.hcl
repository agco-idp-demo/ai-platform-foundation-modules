# Contract tests for the filestore module.
#
# mock_provider is required: the Validate workflow has no GCP credentials, so a real
# provider would fail to configure.

mock_provider "google" {}

variables {
  project                = "test-project"
  region                 = "europe-west3"
  filestore_name         = "test-share"
  filestore_network_name = "projects/test-project/global/networks/test-vpc"
}

# var.zone is a single letter, not a full zone — location is composed as
# "${var.region}-${var.zone}". A caller passing "europe-west3-a" would silently
# build "europe-west3-europe-west3-a", so the contract is worth pinning down.
run "location_is_region_plus_zone_letter" {
  command = plan

  assert {
    condition     = google_filestore_instance.filestore.location == "europe-west3-a"
    error_message = "location must be region plus the single-letter zone suffix."
  }
}

run "zone_override_is_honoured" {
  command = plan

  variables {
    zone = "b"
  }

  assert {
    condition     = google_filestore_instance.filestore.location == "europe-west3-b"
    error_message = "var.zone must select the zone suffix."
  }
}

run "defaults" {
  command = plan

  assert {
    condition     = google_filestore_instance.filestore.tier == "STANDARD"
    error_message = "filestore_tier default changed."
  }

  assert {
    condition     = google_filestore_instance.filestore.file_shares[0].capacity_gb == 1024
    error_message = "filestore_capacity_gb default changed."
  }

  assert {
    condition     = google_filestore_instance.filestore.file_shares[0].name == "shared"
    error_message = "filestore_share_name default changed."
  }

  assert {
    condition     = google_filestore_instance.filestore.networks[0].connect_mode == "PRIVATE_SERVICE_ACCESS"
    error_message = "filestore_network_mode default changed."
  }

  assert {
    condition     = google_filestore_instance.filestore.networks[0].modes == tolist(["MODE_IPV4"])
    error_message = "The module hardcodes MODE_IPV4."
  }
}

# The values dev actually uses. BASIC_HDD is the explicit spelling of the default STANDARD,
# and the network mode matches the default, so this run covers the pass-through rather than a
# different pairing. PRIVATE_SERVICE_CONNECT is deliberately not exercised: it needs a modern
# tier and a reserved_ip_range the module does not expose, so it would fail at the API.
run "overrides_flow_through" {
  command = plan

  variables {
    filestore_tier         = "BASIC_HDD"
    filestore_capacity_gb  = 2048
    filestore_share_name   = "plugins"
    filestore_network_mode = "PRIVATE_SERVICE_ACCESS"
  }

  assert {
    condition = (
      google_filestore_instance.filestore.tier == "BASIC_HDD" &&
      google_filestore_instance.filestore.file_shares[0].capacity_gb == 2048 &&
      google_filestore_instance.filestore.file_shares[0].name == "plugins" &&
      google_filestore_instance.filestore.networks[0].connect_mode == "PRIVATE_SERVICE_ACCESS"
    )
    error_message = "Caller overrides must reach the resource."
  }
}
