# Contract tests for the gke_cluster module.
#
# mock_provider is required: the Validate workflow has no GCP credentials, so a
# real provider would fail to configure. The kubernetes and random providers are
# declared by the Google module and mocked for the same reason.

mock_provider "google" {}
mock_provider "kubernetes" {}
mock_provider "random" {}

# The Google module's outputs index into computed blocks (e.g. the DNS endpoint) that a mocked
# provider leaves empty, so its outputs are stubbed. These tests cover this module's own logic;
# terraform validate covers the call into the Google module.
override_module {
  target = module.gke
  outputs = {
    name               = "test-cluster"
    cluster_id         = "projects/test-project/locations/europe-west3/clusters/test-cluster"
    location           = "europe-west3"
    endpoint           = "203.0.113.10"
    endpoint_dns       = "gke-0000-test.europe-west3.gke.goog"
    ca_certificate     = "bW9jaw=="
    identity_namespace = "test-project.svc.id.goog"
    # Shape of the real output: Linux pools, "", Windows pools, "".
    node_pools_names = ["platform-pool", "", ""]
  }
}

variables {
  project_id            = "test-project"
  environment           = "test"
  cluster_name          = "test-cluster"
  resource_labels       = { environment = "test" }
  network_project_id    = "host-project"
  network_name          = "test-vpc"
  subnetwork_name       = "test-subnet"
  pods_range_name       = "test-pods"
  services_range_name   = "test-services"
  service_account_email = "nodes@test-project.iam.gserviceaccount.com"

  node_pools = {
    platform-pool = {
      machine_type   = "e2-standard-4"
      node_locations = ["europe-west3-a", "europe-west3-b"]
      min_count      = 4
      max_count      = 6
      labels         = { node_role = "platform" }
    }
  }
}

# The pool must reach the Google module with the same shape as the current test cluster:
# cluster-wide counts, two zones, the caller's service account, and no taint.
run "pool_matches_current_cluster" {
  command = plan

  assert {
    condition     = local.node_pools[0].name == "platform-pool"
    error_message = "The map key must be used as the pool name as-is."
  }

  assert {
    condition     = local.node_pools[0].total_min_count == 4 && local.node_pools[0].total_max_count == 6
    error_message = "min_count and max_count must be passed as cluster-wide totals."
  }

  assert {
    condition     = local.node_pools[0].node_locations == "europe-west3-a,europe-west3-b"
    error_message = "node_locations must be passed as the comma-separated string the Google module expects."
  }

  assert {
    condition     = local.node_pools[0].service_account == "nodes@test-project.iam.gserviceaccount.com"
    error_message = "Every pool must run as the caller's service account."
  }

  assert {
    condition     = local.node_pools[0].initial_node_count == 2
    error_message = "With min_count 4 over two zones the pool must start at 2 nodes per zone (4 total)."
  }

  assert {
    condition     = local.node_pools[0].disk_type == "pd-balanced" && local.node_pools[0].disk_size_gb == 100
    error_message = "Disk defaults must match the current cluster (100 GB pd-balanced)."
  }

  assert {
    condition     = local.node_pools_labels["all"]["env"] == "test" && local.node_pools_labels["platform-pool"]["node_role"] == "platform"
    error_message = "Every node must carry the env label, plus the pool's own labels."
  }

  assert {
    condition     = length(local.node_pools_taints["platform-pool"]) == 0
    error_message = "A pool with no taints must pass an empty taint list."
  }

  assert {
    condition     = output.node_pools_names == tolist(["platform-pool"])
    error_message = "node_pools_names must contain only pool names, without the Google module's empty separators."
  }

  assert {
    condition     = output.endpoint_dns == "gke-0000-test.europe-west3.gke.goog"
    error_message = "The DNS endpoint must be exposed; it is the only external way into the cluster by default."
  }
}

# Authorized networks must always be emitted (Trivy GCP-0061, and the IP endpoint closed):
# the Google module only emits the block when gcp_public_cidrs_access_enabled is non-null, so a
# null from the caller must fall back to false.
run "public_cidrs_flag_never_null" {
  command = plan

  variables {
    gcp_public_cidrs_access_enabled = null
  }

  assert {
    condition     = var.gcp_public_cidrs_access_enabled == false
    error_message = "A null gcp_public_cidrs_access_enabled must become false, or authorized networks are silently disabled."
  }
}

# Tainting the only pool took the test cluster down on 2026-08-30; the module must refuse it.
# (Covered by the general rule below: at least one pool must be untainted.)
run "single_tainted_pool_is_rejected" {
  command = plan

  variables {
    node_pools = {
      platform-pool = {
        machine_type = "e2-standard-4"
        min_count    = 1
        max_count    = 2
        taints       = [{ key = "workload", value = "platform", effect = "NO_SCHEDULE" }]
      }
    }
  }

  expect_failures = [var.node_pools]
}

# With a second, untainted pool for system pods, a taint is allowed.
run "taint_allowed_with_a_second_pool" {
  command = plan

  variables {
    node_pools = {
      system-pool = {
        machine_type = "e2-standard-2"
        min_count    = 1
        max_count    = 2
      }
      platform-pool = {
        machine_type = "e2-standard-4"
        min_count    = 1
        max_count    = 2
        taints       = [{ key = "workload", value = "platform", effect = "NO_SCHEDULE" }]
      }
    }
  }

  assert {
    condition     = length(local.node_pools_taints["platform-pool"]) == 1 && length(local.node_pools_taints["system-pool"]) == 0
    error_message = "Taints must land only on the pool that declares them."
  }
}

run "min_above_max_is_rejected" {
  command = plan

  variables {
    node_pools = {
      platform-pool = {
        machine_type = "e2-standard-4"
        min_count    = 5
        max_count    = 2
      }
    }
  }

  expect_failures = [var.node_pools]
}

run "unknown_release_channel_is_rejected" {
  command = plan

  variables {
    release_channel = "NIGHTLY"
  }

  expect_failures = [var.release_channel]
}

run "unknown_gateway_api_channel_is_rejected" {
  command = plan

  variables {
    gateway_api_channel = "CHANNEL_EXPERIMENTAL"
  }

  expect_failures = [var.gateway_api_channel]
}

run "empty_labels_are_rejected" {
  command = plan

  variables {
    resource_labels = {}
  }

  expect_failures = [var.resource_labels]
}

# Two pools, both tainted: system pods still have nowhere to run.
run "all_pools_tainted_is_rejected" {
  command = plan

  variables {
    node_pools = {
      system-pool = {
        machine_type = "e2-standard-2"
        min_count    = 1
        max_count    = 2
        taints       = [{ key = "dedicated", value = "system", effect = "NO_SCHEDULE" }]
      }
      platform-pool = {
        machine_type = "e2-standard-4"
        min_count    = 1
        max_count    = 2
        taints       = [{ key = "workload", value = "platform", effect = "NO_SCHEDULE" }]
      }
    }
  }

  expect_failures = [var.node_pools]
}

# "all" is the Google module's every-pool key; a pool with that name would apply its labels and
# taints cluster-wide.
run "reserved_pool_name_all_is_rejected" {
  command = plan

  variables {
    node_pools = {
      all = {
        machine_type = "e2-standard-4"
        min_count    = 1
        max_count    = 2
      }
    }
  }

  expect_failures = [var.node_pools]
}

# Release channel clusters cannot turn node auto-upgrade off.
run "auto_upgrade_false_is_rejected" {
  command = plan

  variables {
    node_pools = {
      platform-pool = {
        machine_type = "e2-standard-4"
        min_count    = 1
        max_count    = 2
        auto_upgrade = false
      }
    }
  }

  expect_failures = [var.node_pools]
}

# An explicit initial_node_count wins over the computed one.
run "explicit_initial_node_count_is_used" {
  command = plan

  variables {
    node_pools = {
      platform-pool = {
        machine_type       = "e2-standard-4"
        node_locations     = ["europe-west3-a", "europe-west3-b"]
        min_count          = 4
        max_count          = 6
        initial_node_count = 3
      }
    }
  }

  assert {
    condition     = local.node_pools[0].initial_node_count == 3
    error_message = "An explicit initial_node_count must be passed through unchanged."
  }
}

# A pool without GPU fields must reach the Google module with a count of 0, so no
# guest_accelerator block is added and existing pools do not change.
run "pool_without_gpu_has_no_accelerator" {
  command = plan

  assert {
    condition     = local.node_pools[0].accelerator_count == 0 && local.node_pools[0].accelerator_type == ""
    error_message = "A pool without GPU fields must pass accelerator_count 0 and an empty accelerator_type."
  }
}

run "gpu_pool_is_passed_through" {
  command = plan

  variables {
    node_pools = {
      system-pool = {
        machine_type = "e2-standard-2"
        min_count    = 1
        max_count    = 2
      }
      gpu-pool = {
        machine_type      = "g2-standard-8"
        min_count         = 0
        max_count         = 2
        spot              = true
        accelerator_type  = "nvidia-l4"
        accelerator_count = 1
      }
    }
  }

  assert {
    condition = anytrue([
      for p in local.node_pools : p.name == "gpu-pool" && p.accelerator_type == "nvidia-l4" && p.accelerator_count == 1 && p.gpu_driver_version == "LATEST" && p.spot
    ])
    error_message = "The GPU pool must reach the Google module with its accelerator, the LATEST driver and spot."
  }
}

run "gpu_count_without_type_is_rejected" {
  command = plan

  variables {
    node_pools = {
      gpu-pool = {
        machine_type      = "g2-standard-8"
        min_count         = 0
        max_count         = 2
        accelerator_count = 1
      }
    }
  }

  expect_failures = [var.node_pools]
}

run "unknown_gpu_driver_version_is_rejected" {
  command = plan

  variables {
    node_pools = {
      gpu-pool = {
        machine_type       = "g2-standard-8"
        min_count          = 0
        max_count          = 2
        accelerator_type   = "nvidia-l4"
        accelerator_count  = 1
        gpu_driver_version = "535"
      }
    }
  }

  expect_failures = [var.node_pools]
}

# GKE taints GPU nodes when non-GPU pools exist, so an untainted GPU pool cannot host system pods.
run "tainted_cpu_pool_with_untainted_gpu_pool_is_rejected" {
  command = plan

  variables {
    node_pools = {
      platform-pool = {
        machine_type = "e2-standard-4"
        min_count    = 1
        max_count    = 2
        taints       = [{ key = "workload", value = "platform", effect = "NO_SCHEDULE" }]
      }
      gpu-pool = {
        machine_type      = "g2-standard-8"
        min_count         = 0
        max_count         = 2
        accelerator_type  = "nvidia-l4"
        accelerator_count = 1
        taints            = []
      }
    }
  }

  expect_failures = [var.node_pools]
}

# A GPU-only cluster gets no GKE GPU taint, so an untainted GPU pool is enough.
run "gpu_only_cluster_is_allowed" {
  command = plan

  variables {
    node_pools = {
      gpu-pool = {
        machine_type      = "g2-standard-8"
        min_count         = 1
        max_count         = 2
        accelerator_type  = "nvidia-l4"
        accelerator_count = 1
      }
    }
  }

  assert {
    condition     = local.node_pools[0].accelerator_count == 1
    error_message = "A GPU-only cluster with an untainted pool must be accepted."
  }
}

run "negative_accelerator_count_is_rejected" {
  command = plan

  variables {
    node_pools = {
      gpu-pool = {
        machine_type      = "g2-standard-8"
        min_count         = 0
        max_count         = 2
        accelerator_type  = "nvidia-l4"
        accelerator_count = -1
      }
    }
  }

  expect_failures = [var.node_pools]
}

run "fractional_accelerator_count_is_rejected" {
  command = plan

  variables {
    node_pools = {
      gpu-pool = {
        machine_type      = "g2-standard-8"
        min_count         = 0
        max_count         = 2
        accelerator_type  = "nvidia-l4"
        accelerator_count = 0.5
      }
    }
  }

  expect_failures = [var.node_pools]
}

# The Google module builds the temporary default-pool from the first pool. A spot C3 pool sorted
# first by name blocked cluster creation on a zonal stockout on 2026-10-21.
run "on_demand_pool_is_first" {
  command = plan

  variables {
    node_pools = {
      cpu-pool = {
        machine_type = "c3-standard-8"
        min_count    = 0
        max_count    = 4
        spot         = true
        taints       = [{ key = "node_role", value = "cpu", effect = "NO_SCHEDULE" }]
      }
      gpu-pool = {
        machine_type      = "g2-standard-8"
        min_count         = 0
        max_count         = 2
        accelerator_type  = "nvidia-l4"
        accelerator_count = 1
        taints            = [{ key = "node_role", value = "gpu", effect = "NO_SCHEDULE" }]
      }
      system-pool = {
        machine_type = "e2-standard-2"
        min_count    = 2
        max_count    = 3
      }
    }
  }

  assert {
    condition     = local.node_pools[0].name == "system-pool" && length(local.node_pools) == 3
    error_message = "An on-demand, non-GPU pool must come first, and no pool may be dropped."
  }
}
