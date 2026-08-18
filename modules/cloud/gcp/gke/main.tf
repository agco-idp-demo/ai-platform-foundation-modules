###############################################
#  GKE Private Cluster
###############################################

resource "google_container_cluster" "gke_cluster" {
  name     = var.gke_cluster_name
  location = var.region
  project  = var.project

  # Delete the default node pool immediately — custom node pools are defined in nodepools.tf
  remove_default_node_pool = true
  initial_node_count       = 1

  network    = var.network_name
  subnetwork = var.subnet_name

  datapath_provider = var.datapath_provider
  resource_labels   = var.resource_labels

  # Enables Workload Identity — allows pods to authenticate to GCP APIs without service account keys
  workload_identity_config {
    workload_pool = "${var.project}.svc.id.goog"
  }

  # Node auto-provisioning (cluster autoscaler) — disabled in dev, can be enabled for prod
  cluster_autoscaling {
    enabled             = var.cluster_autoscaling.enable
    autoscaling_profile = var.cluster_autoscaling.autoscaling_profile
    dynamic "resource_limits" {
      for_each = var.cluster_autoscaling.resource_limits
      content {
        resource_type = resource_limits.value.resource_type
        minimum       = resource_limits.value.minimum
        maximum       = resource_limits.value.maximum
      }
    }
    auto_provisioning_defaults {
      service_account = var.service_account_email
      oauth_scopes = [
        "https://www.googleapis.com/auth/cloud-platform"
      ]
    }
  }

  # Secondary IP range for pods — required for Shared VPC deployments
  ip_allocation_policy {
    cluster_secondary_range_name  = var.secondary_range_name
    services_secondary_range_name = var.services_secondary_range_name
  }

  logging_config {
    enable_components = var.logging_component_config
  }

  monitoring_config {
    enable_components = var.monitoring_component_config
    managed_prometheus {
      enabled = var.enable_managed_prometheus
    }
  }

  # Nodes have private IPs only. The control plane endpoint is public unless
  # enable_private_endpoint is set; access to it is unrestricted unless
  # master_authorized_networks is populated.
  private_cluster_config {
    enable_private_nodes    = var.enable_private_nodes
    enable_private_endpoint = var.enable_private_endpoint
  }

  dynamic "release_channel" {
    for_each = var.release_channel == null ? [] : [var.release_channel]
    content {
      channel = release_channel.value
    }
  }

  dynamic "master_authorized_networks_config" {
    for_each = length(var.master_authorized_networks) > 0 ? [1] : []
    content {
      gcp_public_cidrs_access_enabled = var.gcp_public_cidrs_access_enabled

      dynamic "cidr_blocks" {
        for_each = var.master_authorized_networks
        content {
          cidr_block   = cidr_blocks.value.cidr_block
          display_name = cidr_blocks.value.display_name
        }
      }
    }
  }

  addons_config {
    horizontal_pod_autoscaling {
      disabled = !var.addons.horizontal_pod_autoscaling
    }
    gcp_filestore_csi_driver_config {
      enabled = var.addons.filestore_csi_driver
    }
    network_policy_config {
      disabled = !var.addons.network_policy
    }
  }

  dynamic "network_policy" {
    for_each = var.network_policy_enabled ? [1] : []
    content {
      enabled  = true
      provider = var.network_policy_provider
    }
  }

  dynamic "maintenance_policy" {
    for_each = var.maintenance_policy == null ? [] : [var.maintenance_policy]
    content {
      dynamic "daily_maintenance_window" {
        for_each = maintenance_policy.value.daily_maintenance_window == null ? [] : [maintenance_policy.value.daily_maintenance_window]
        content {
          start_time = daily_maintenance_window.value.start_time
        }
      }

      dynamic "recurring_window" {
        for_each = maintenance_policy.value.recurring_window == null ? [] : [maintenance_policy.value.recurring_window]
        content {
          start_time = recurring_window.value.start_time
          end_time   = recurring_window.value.end_time
          recurrence = recurring_window.value.recurrence
        }
      }
    }
  }

  deletion_protection = var.deletion_protection

  # Service account for the transient default node pool created during cluster
  # provisioning (removed immediately via remove_default_node_pool). Without this,
  # GKE falls back to the Compute Engine default SA, which is disabled in prd.
  node_config {
    service_account = var.service_account_email
    oauth_scopes = [
      "https://www.googleapis.com/auth/cloud-platform"
    ]
  }

  # node_config only matters at create time (the default node pool is removed).
  # Ignore post-create changes so existing clusters are not force-recreated.
  lifecycle {
    ignore_changes = [node_config]
  }
}
