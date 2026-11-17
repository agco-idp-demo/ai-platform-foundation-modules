###############################################
#  AGCO management cluster
#
#  A thin wrapper around Google's private-cluster module. Most settings are inputs, and the
#  defaults reproduce the current test management cluster (agco-dt-aiplatform-tst-gke).
#  Callers are expected to pass the values explicitly so the deployed configuration is
#  readable from the caller. A small baseline is fixed and not configurable: the default node
#  pool is removed, no service account is created, and shielded nodes, the GKE_METADATA
#  metadata server and a closed kubelet read-only port are always on.
#
#  Several values are always passed because the Google module's defaults differ from what
#  GKE applies on its own (and from the live cluster): DNS cache, security posture and the
#  default node pool are the main ones.
###############################################

# Trivy GCP-0052 and GCP-0060 are false positives here. They require logging_service and
# monitoring_service to be set on the cluster, but the provider rejects those together with
# logging_config / monitoring_config, so the Google module leaves them null whenever log or
# metric components or Managed Prometheus are configured (always, in this module). GKE still
# runs Cloud Logging and Cloud Monitoring for Kubernetes: the current test cluster reports
# logging.googleapis.com/kubernetes and monitoring.googleapis.com/kubernetes.
#
# Trivy GCP-0057 is also a false positive. The Google module sets each pool's metadata mode
# inside a dynamic block (lookup over the block iterator), which Trivy cannot evaluate, so it
# assumes UNSPECIFIED. node_metadata below is GKE_METADATA and the plan sets
# workload_metadata_config.mode = "GKE_METADATA" on every pool.
# trivy:ignore:AVD-GCP-0052 trivy:ignore:AVD-GCP-0060 trivy:ignore:AVD-GCP-0057
module "gke" {
  source  = "terraform-google-modules/kubernetes-engine/google//modules/private-cluster"
  version = "45.0.0"

  project_id = var.project_id
  name       = var.cluster_name
  regional   = true
  region     = var.region

  # Shared VPC
  network_project_id = var.network_project_id
  network            = var.network_name
  subnetwork         = var.subnetwork_name
  ip_range_pods      = var.pods_range_name
  ip_range_services  = var.services_range_name

  # Private nodes, public endpoint. No master_ipv4_cidr_block: like the current cluster, the
  # control plane takes its private endpoint from the node subnet instead of a dedicated /28.
  # Setting one later is ForceNew and recreates the cluster.
  enable_private_nodes    = var.enable_private_nodes
  enable_private_endpoint = var.enable_private_endpoint

  # Control plane access. Authorized networks are always enabled: gcp_public_cidrs_access_enabled
  # is never null, so the Google module always emits the block. With no CIDRs the public IP
  # endpoint accepts no external traffic, and clients (CI, kubectl) use the DNS endpoint, where
  # every request is authorised by IAM.
  master_authorized_networks      = var.master_authorized_networks
  gcp_public_cidrs_access_enabled = var.gcp_public_cidrs_access_enabled
  dns_allow_external_traffic      = var.dns_allow_external_traffic

  # Versions follow the release channel; no pinned control plane version.
  release_channel    = var.release_channel
  kubernetes_version = "latest"

  maintenance_start_time = var.maintenance_window.start_time
  maintenance_end_time   = var.maintenance_window.end_time
  maintenance_recurrence = var.maintenance_window.recurrence

  # Nodes use an existing service account; the module must not create its own.
  create_service_account = false
  service_account        = var.service_account_email

  # The default pool is only a bootstrap step; GKE needs at least one node to create it.
  remove_default_node_pool = true
  initial_node_count       = 1

  # Variable defaults match the current cluster. dns_cache and security posture are on there
  # by GKE default but off by default in the Google module, so they are always passed.
  horizontal_pod_autoscaling = var.addons.horizontal_pod_autoscaling
  http_load_balancing        = var.addons.http_load_balancing
  gce_pd_csi_driver          = var.addons.gce_pd_csi_driver
  filestore_csi_driver       = var.addons.filestore_csi_driver
  dns_cache                  = var.addons.dns_cache
  gcs_fuse_csi_driver        = var.addons.gcs_fuse_csi_driver

  network_policy          = var.network_policy_enabled
  network_policy_provider = var.network_policy_provider

  gateway_api_channel = var.gateway_api_channel

  security_posture_mode               = var.security_posture.mode
  security_posture_vulnerability_mode = var.security_posture.vulnerability_mode

  # Security baseline, not configurable: shielded nodes, Workload Identity metadata server,
  # kubelet read-only port closed.
  enable_shielded_nodes                  = true
  node_metadata                          = "GKE_METADATA"
  insecure_kubelet_readonly_port_enabled = false

  logging_enabled_components           = var.logging_enabled_components
  monitoring_enabled_components        = var.monitoring_enabled_components
  monitoring_enable_managed_prometheus = var.enable_managed_prometheus

  cluster_resource_labels = var.resource_labels
  deletion_protection     = var.deletion_protection

  node_pools        = local.node_pools
  node_pools_labels = local.node_pools_labels
  node_pools_taints = local.node_pools_taints
}
