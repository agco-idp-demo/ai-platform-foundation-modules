# Three node pools with dedicated roles:
#   system_pool   — runs Kubernetes system components (kube-system pods)
#   api_node_pool — runs Fiftyone Teams application pods, autoscaled
#   stateful_pool — runs MongoDB; uses pd-ssd and is tainted to prevent other workloads

# System node pool — dedicated to kube-system and cluster management pods.
# Tainted so only pods with the matching toleration are scheduled here.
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
    metadata     = each.value.node_config.metadata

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