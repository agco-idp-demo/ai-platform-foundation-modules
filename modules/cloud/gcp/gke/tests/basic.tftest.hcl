# Contract tests for the gke module.
#
# mock_provider is required: the Validate workflow has no GCP credentials, so a
# real provider would fail to configure. Mocking keeps these runnable in CI while
# still exercising every config-derived value.

mock_provider "google" {}

variables {
  project                 = "test-project"
  region                  = "europe-west3"
  environment             = "test"
  gke_cluster_name        = "test-cluster"
  network_name            = "projects/test-project/global/networks/test-vpc"
  subnet_name             = "projects/test-project/regions/europe-west3/subnetworks/test-subnet"
  secondary_range_name    = "test-pods"
  service_account_email   = "nodes@test-project.iam.gserviceaccount.com"
  enable_private_nodes    = true
  enable_private_endpoint = false
}

# A pool that sets only the required fields must not gain blocks it never asked for.
# This is the regression that silently breaks if a `dynamic` block is rewritten as a
# plain block: Terraform would emit taint/autoscaling with null or zero values.
run "omitted_optional_blocks_emit_nothing" {
  command = plan

  variables {
    node_pool = {
      plain = {
        node_count = 1
        node_config = {
          machine_type = "e2-standard-2"
          disk_size_gb = 50
        }
      }
    }
  }

  assert {
    condition     = length(google_container_node_pool.node_pool["plain"].node_config[0].taint) == 0
    error_message = "A pool with no taints must emit no taint block."
  }

  assert {
    condition     = length(google_container_node_pool.node_pool["plain"].autoscaling) == 0
    error_message = "A pool with no autoscaling must emit no autoscaling block, or GKE picks its own defaults."
  }

  assert {
    condition     = google_container_node_pool.node_pool["plain"].name == "test-cluster-plain"
    error_message = "Pool name must be the cluster name plus the map key; GKE cannot rename a pool in place."
  }

  assert {
    condition     = google_container_node_pool.node_pool["plain"].node_config[0].labels["env"] == "test"
    error_message = "The module must always apply the env label."
  }

  assert {
    condition     = google_container_node_pool.node_pool["plain"].node_config[0].service_account == "nodes@test-project.iam.gserviceaccount.com"
    error_message = "A pool with no service_account override must fall back to var.service_account_email."
  }
}

# The mirror of the above: when the caller does supply the optional blocks, they
# must land with the right values.
run "optional_blocks_are_emitted_when_set" {
  command = plan

  variables {
    node_pool = {
      gpu = {
        node_locations = ["europe-west3-b"]
        autoscaling = {
          min_node_count  = 0
          max_node_count  = 3
          location_policy = "ANY"
        }
        node_config = {
          machine_type = "g2-standard-8"
          disk_size_gb = 100
          disk_type    = "pd-ssd"
          labels       = { workload-type = "gpu" }
          taints = [
            { key = "nvidia.com/gpu", value = "present", effect = "NO_SCHEDULE" },
          ]
          guest_accelerator = {
            type  = "nvidia-l4"
            count = 1
          }
        }
      }
    }
  }

  assert {
    condition     = length(google_container_node_pool.node_pool["gpu"].node_config[0].taint) == 1
    error_message = "One taint supplied must produce exactly one taint block."
  }

  assert {
    condition = (
      google_container_node_pool.node_pool["gpu"].node_config[0].taint[0].key == "nvidia.com/gpu" &&
      google_container_node_pool.node_pool["gpu"].node_config[0].taint[0].value == "present" &&
      google_container_node_pool.node_pool["gpu"].node_config[0].taint[0].effect == "NO_SCHEDULE"
    )
    error_message = "GPU taint must match the tolerations the workloads declare, or pods stay Pending."
  }

  assert {
    condition = (
      google_container_node_pool.node_pool["gpu"].node_config[0].guest_accelerator[0].type == "nvidia-l4" &&
      google_container_node_pool.node_pool["gpu"].node_config[0].guest_accelerator[0].count == 1
    )
    error_message = "guest_accelerator must be emitted with the supplied type and count."
  }

  assert {
    condition     = google_container_node_pool.node_pool["gpu"].node_config[0].guest_accelerator[0].gpu_driver_installation_config[0].gpu_driver_version == "LATEST"
    error_message = "gpu_driver_version must default to LATEST when the caller omits it."
  }

  assert {
    condition     = length(google_container_node_pool.node_pool["gpu"].autoscaling) == 1
    error_message = "An autoscaled pool must emit exactly one autoscaling block."
  }

  assert {
    condition     = google_container_node_pool.node_pool["gpu"].node_config[0].labels["env"] == "test"
    error_message = "Caller labels must be merged with the module's env label, not replace it."
  }
}

# Several taints on one pool: the list-driven dynamic must emit all of them.
# A single-object implementation would silently keep only the first.
run "multiple_taints_all_emitted" {
  command = plan

  variables {
    node_pool = {
      tainted = {
        node_count = 1
        node_config = {
          machine_type = "e2-standard-2"
          taints = [
            { key = "a", value = "1", effect = "NO_SCHEDULE" },
            { key = "b", value = "2", effect = "PREFER_NO_SCHEDULE" },
            { key = "c", value = "3", effect = "NO_EXECUTE" },
          ]
        }
      }
    }
  }

  assert {
    condition     = length(google_container_node_pool.node_pool["tainted"].node_config[0].taint) == 3
    error_message = "All supplied taints must be emitted."
  }
}

# The module must build any number of differently-shaped pools from one map —
# the whole point of the generalisation. A map(any) type would reject this,
# because the entries do not unify to a single type.
run "pools_of_different_shapes_coexist" {
  command = plan

  variables {
    node_pool = {
      fixed = {
        node_count = 2
        node_config = {
          machine_type = "e2-medium"
        }
      }
      autoscaled = {
        autoscaling = {
          total_min_node_count = 1
          total_max_node_count = 5
        }
        node_config = {
          machine_type = "e2-standard-4"
          spot         = true
        }
      }
    }
  }

  assert {
    condition     = length(google_container_node_pool.node_pool) == 2
    error_message = "Both pools must be created."
  }

  assert {
    condition     = length(google_container_node_pool.node_pool["fixed"].autoscaling) == 0
    error_message = "The fixed-size pool must not gain an autoscaling block from its sibling."
  }

  assert {
    condition     = length(google_container_node_pool.node_pool["autoscaled"].autoscaling) == 1
    error_message = "The autoscaled pool must keep its autoscaling block."
  }
}

# An empty map must be valid: a caller may want a cluster with no pools of its own.
run "no_pools_is_valid" {
  command = plan

  variables {
    node_pool = {}
  }

  assert {
    condition     = length(google_container_node_pool.node_pool) == 0
    error_message = "An empty node_pool map must create no node pools."
  }

  assert {
    condition     = google_container_cluster.gke_cluster.name == "test-cluster"
    error_message = "The cluster must still be created when no pools are defined."
  }
}

# Cluster-level defaults must stay off, so that adding these inputs never
# changed behaviour for an existing consumer.
run "cluster_optional_blocks_default_off" {
  command = plan

  variables {
    node_pool = {}
  }

  assert {
    condition     = length(google_container_cluster.gke_cluster.master_authorized_networks_config) == 0
    error_message = "An empty master_authorized_networks list must emit no block."
  }

  assert {
    condition     = length(google_container_cluster.gke_cluster.network_policy) == 0
    error_message = "network_policy must not be emitted unless network_policy_enabled is true."
  }

  assert {
    condition     = length(google_container_cluster.gke_cluster.maintenance_policy) == 0
    error_message = "maintenance_policy must not be emitted unless the caller supplies one."
  }

  assert {
    condition     = length(google_container_cluster.gke_cluster.release_channel) == 0
    error_message = "release_channel must not be emitted unless the caller supplies one."
  }

  assert {
    condition     = google_container_cluster.gke_cluster.addons_config[0].horizontal_pod_autoscaling[0].disabled == false
    error_message = "addons.horizontal_pod_autoscaling defaults to true, so disabled must be false. A flipped polarity here silently reverses HPA for every consumer."
  }

  assert {
    condition     = google_container_cluster.gke_cluster.addons_config[0].gcp_filestore_csi_driver_config[0].enabled == true
    error_message = "addons.filestore_csi_driver defaults to true, so enabled must be true."
  }

  assert {
    condition     = google_container_cluster.gke_cluster.addons_config[0].network_policy_config[0].disabled == true
    error_message = "addons.network_policy defaults to false, so disabled must be true."
  }

  assert {
    condition     = google_container_cluster.gke_cluster.deletion_protection == true
    error_message = "deletion_protection must default to true."
  }
}
