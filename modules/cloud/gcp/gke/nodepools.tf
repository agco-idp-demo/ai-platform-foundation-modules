# Three node pools with dedicated roles:
#   system_pool   — runs Kubernetes system components (kube-system pods)
#   api_node_pool — runs Fiftyone Teams application pods, autoscaled
#   stateful_pool — runs MongoDB; uses pd-ssd and is tainted to prevent other workloads

# System node pool — dedicated to kube-system and cluster management pods.
# Tainted so only pods with the matching toleration are scheduled here.
/* resource "google_container_node_pool" "system_pool" {
  name           = "${var.gke_cluster_name}-system-pool"
  cluster        = google_container_cluster.gke_cluster.name
  location       = var.region
  node_locations = ["${var.region}-a"]
  node_count     = var.system_pool_node_count

  node_config {
    machine_type = var.system_pool_instance_type
    disk_size_gb = var.system_pool_disk_size

    labels = {
      node_role = "system"
      env       = var.environment
    }

    taint {
      key    = "system"
      value  = "true"
      effect = "NO_SCHEDULE"
    }

    service_account = var.service_account_email
    oauth_scopes = [
      "https://www.googleapis.com/auth/cloud-platform"
    ]

    workload_metadata_config {
      mode = "GKE_METADATA"
    }

    shielded_instance_config {
      enable_secure_boot          = true
      enable_integrity_monitoring = true
    }
  }

  management {
    auto_repair  = true
    auto_upgrade = true
  }

  upgrade_settings {
    max_surge       = 1
    max_unavailable = 0
  }
}

# API node pool — runs Fiftyone Teams application pods.
# Autoscaling is configured; node_count is ignored after initial creation.
resource "google_container_node_pool" "api_node_pool" {
  name           = "${var.gke_cluster_name}-api-pool"
  location       = var.region
  cluster        = google_container_cluster.gke_cluster.name
  node_count     = var.node_count
  node_locations = ["${var.region}-a"]
  autoscaling {
    total_min_node_count = var.min_node_count
    total_max_node_count = var.max_node_count
  }

  # Ignore node_count changes after creation — autoscaler manages it
  lifecycle {
    ignore_changes = [node_count]
  }

  node_config {
    machine_type = var.gke_instance_type
    disk_size_gb = var.gke_disk_size

    tags = var.gke_network_tags

    labels = {
      node_role = "api"
      env       = var.environment
    }

    workload_metadata_config {
      mode = "GKE_METADATA"
    }

    shielded_instance_config {
      enable_secure_boot          = true
      enable_integrity_monitoring = true
    }

    service_account = var.service_account_email
    oauth_scopes = [
      "https://www.googleapis.com/auth/cloud-platform"
    ]
  }

  network_config {
    enable_private_nodes = var.enable_private_nodes
  }

  management {
    auto_repair  = true
    auto_upgrade = true
  }

  upgrade_settings {
    max_surge       = 1
    max_unavailable = 0
  }
}

# Stateful node pool — dedicated to MongoDB.
# Uses pd-ssd for low-latency disk I/O. Tainted to prevent non-MongoDB pods from landing here.
resource "google_container_node_pool" "stateful_pool" {
  name           = "${var.gke_cluster_name}-stateful-pool"
  cluster        = google_container_cluster.gke_cluster.name
  location       = var.region
  node_locations = ["${var.region}-a"]
  node_count     = var.stateful_pool_node_count

  node_config {
    machine_type = var.stateful_pool_machine_type
    disk_size_gb = var.stateful_pool_disk_size
    disk_type    = "pd-ssd"

    labels = {
      node_role = "stateful"
      env       = var.environment
    }

    taint {
      key    = "stateful"
      value  = "true"
      effect = "NO_SCHEDULE"
    }

    workload_metadata_config {
      mode = "GKE_METADATA"
    }
    shielded_instance_config {
      enable_secure_boot          = true
      enable_integrity_monitoring = true
    }

    service_account = var.service_account_email
    oauth_scopes = [
      "https://www.googleapis.com/auth/cloud-platform"
    ]
  }

  management {
    auto_repair  = true
    auto_upgrade = true
  }

  upgrade_settings {
    max_surge       = 1
    max_unavailable = 0
  }
}

# GPU node pool — dedicated to GPU workloads.
# Tainted to prevent non-GPU pods from landing here. Uses instances for cost savings.
resource "google_container_node_pool" "gpu_pool" {
  for_each = var.node_pool

  name     = "${var.gke_cluster_name}-${each.key}"
  cluster  = google_container_cluster.gke_cluster.name
  location = var.region

  node_locations = each.value.node_locations

  autoscaling {
    min_node_count  = each.value.autoscaling.min_node_count
    max_node_count  = each.value.autoscaling.max_node_count
    location_policy = each.value.autoscaling.location_policy
  }

  node_config {
    spot         = each.value.node_config.spot
    machine_type = each.value.node_config.machine_type
    disk_size_gb = each.value.node_config.disk_size_gb
    disk_type    = each.value.node_config.disk_type

    labels = {
      node_role       = "api"
      env             = var.environment
      "workload-type" = "gpu"
    }

    taint {
      key    = "nvidia.com/gpu"
      value  = "present"
      effect = "NO_SCHEDULE"
    }

    workload_metadata_config {
      mode = "GKE_METADATA"
    }

    shielded_instance_config {
      enable_secure_boot          = true
      enable_integrity_monitoring = true
    }

    service_account = var.service_account_email
    oauth_scopes = [
      "https://www.googleapis.com/auth/cloud-platform"
    ]

    guest_accelerator {
      type  = each.value.guest_accelerator.type
      count = each.value.guest_accelerator.count

      gpu_driver_installation_config {
        gpu_driver_version = each.value.gpu_driver_installation_config.gpu_driver_version
      }
    }
  }

  management {
    auto_repair  = true
    auto_upgrade = true
  }

  upgrade_settings {
    max_surge       = 1
    max_unavailable = 0
  }

  lifecycle {
    ignore_changes = [
      node_config[0].labels,
    ]
  }
}
 */

resource "google_container_node_pool" "node_pool" {
  for_each = var.node_pool

  name           = "${var.gke_cluster_name}-${each.key}"
  cluster        = google_container_cluster.gke_cluster.name
  location       = var.region
  node_locations = each.value.node_locations
  node_count     = each.value.node_count

  dynamic "autoscaling" {
    for_each = each.value.autoscaling == null ? [] : [each.value.autoscaling]
    content {
      min_node_count       = autoscaling.value.min_node_count
      max_node_count       = autoscaling.value.max_node_count
      total_min_node_count = autoscaling.value.total_min_node_count
      total_max_node_count = autoscaling.value.total_max_node_count
      location_policy      = autoscaling.value.location_policy
    }
  }

  node_config {
    machine_type = each.value.node_config.machine_type
    disk_size_gb = each.value.node_config.disk_size_gb
    disk_type    = each.value.node_config.disk_type
    image_type   = each.value.node_config.image_type
    spot         = each.value.node_config.spot
    tags         = each.value.node_config.tags

    labels = merge({ env = var.environment }, each.value.node_config.labels)

    service_account = coalesce(each.value.node_config.service_account, var.service_account_email)
    oauth_scopes    = each.value.node_config.oauth_scopes

    dynamic "taint" {
      for_each = each.value.node_config.taints
      content {
        key    = taint.value.key
        value  = taint.value.value
        effect = taint.value.effect
      }
    }

    dynamic "guest_accelerator" {
      for_each = each.value.node_config.guest_accelerator == null ? [] : [each.value.node_config.guest_accelerator]
      content {
        type  = guest_accelerator.value.type
        count = guest_accelerator.value.count
        gpu_driver_installation_config {
          gpu_driver_version = guest_accelerator.value.gpu_driver_version
        }
      }
    }

    workload_metadata_config {
      mode = each.value.node_config.workload_metadata_mode
    }

    shielded_instance_config {
      enable_secure_boot          = each.value.node_config.enable_secure_boot
      enable_integrity_monitoring = each.value.node_config.enable_integrity_monitoring
    }
  }

  dynamic "network_config" {
    for_each = each.value.enable_private_nodes == null ? [] : [each.value.enable_private_nodes]
    content {
      enable_private_nodes = network_config.value
    }
  }

  management {
    auto_repair  = each.value.management.auto_repair
    auto_upgrade = each.value.management.auto_upgrade
  }

  upgrade_settings {
    max_surge       = each.value.upgrade_settings.max_surge
    max_unavailable = each.value.upgrade_settings.max_unavailable
  }

  lifecycle {
    ignore_changes = [node_count]
  }
}