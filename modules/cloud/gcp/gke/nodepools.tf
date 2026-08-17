# One google_container_node_pool per entry in var.node_pool. Roles, labels, taints and
# accelerators are entirely caller-defined; the module adds only the env label.
#
# Pool names are "${gke_cluster_name}-${map key}". GKE cannot rename a node pool in place,
# so changing a map key destroys and recreates that pool.
#
# ignore_changes cannot vary per for_each key, so the node_count rule below applies to every
# pool. That is required by the autoscaled pools, whose node_count GKE owns.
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
    ignore_changes = each.value.autoscaling == null ? [] : ["node_count"]
  }
}