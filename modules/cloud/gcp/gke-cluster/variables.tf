variable "project_id" {
  description = "Project the cluster is created in."
  type        = string
}

variable "region" {
  description = "Region of the cluster. The cluster is always regional."
  type        = string
  default     = "europe-west3"
}

variable "environment" {
  description = "Environment name (e.g. stg, tst, prd). Added to every node as the env label."
  type        = string
}

variable "cluster_name" {
  description = "Name of the GKE cluster. ForceNew: changing it destroys and recreates the cluster."
  type        = string
}

# ---------------------------------------------------------------------------------------------------------------------
# Network — Shared VPC. Names, not self-links: the Google module builds the self-links itself.
# All of these are ForceNew.
# ---------------------------------------------------------------------------------------------------------------------

variable "network_project_id" {
  description = "Shared VPC host project that owns the network."
  type        = string
}

variable "network_name" {
  description = "Name of the Shared VPC network."
  type        = string
}

variable "subnetwork_name" {
  description = "Name of the subnet the nodes use."
  type        = string
}

variable "pods_range_name" {
  description = "Name of the subnet's secondary range used for Pods."
  type        = string
}

variable "services_range_name" {
  description = "Name of the subnet's secondary range used for Services."
  type        = string
}

# ---------------------------------------------------------------------------------------------------------------------
# Identity
# ---------------------------------------------------------------------------------------------------------------------

variable "service_account_email" {
  description = "Existing service account used by the nodes. The module never creates one."
  type        = string
}

# ---------------------------------------------------------------------------------------------------------------------
# Control plane
# ---------------------------------------------------------------------------------------------------------------------

variable "enable_private_nodes" {
  description = "Give nodes private IPs only. ForceNew."
  type        = bool
  default     = true
}

variable "enable_private_endpoint" {
  description = "Turn off the control plane's public IP endpoint, leaving only the private IP endpoint. The DNS endpoint is configured separately and stays reachable from outside while dns_allow_external_traffic is true; CI and kubectl use it, so they are unaffected."
  type        = bool
  default     = false
}

variable "master_authorized_networks" {
  description = "CIDR blocks allowed to reach the control plane's IP endpoints. Authorized networks are always enabled, so an empty list means no external IP can reach the public IP endpoint; use the DNS endpoint instead."
  type = list(object({
    cidr_block   = string
    display_name = string
  }))
  default = []
}

variable "gcp_public_cidrs_access_enabled" {
  description = "Also allow all Google Cloud public IP ranges to reach the IP endpoints. GitHub-hosted runners are not on Google Cloud, so this does not help CI."
  type        = bool
  default     = false
  nullable    = false
}

variable "dns_allow_external_traffic" {
  description = "Allow access to the control plane through its DNS endpoint from outside the VPC. Every request is authorised by IAM (container.clusters.connect). This is how CI reaches the cluster while the IP endpoint is closed."
  type        = bool
  default     = true
}

variable "release_channel" {
  description = "GKE release channel: RAPID, REGULAR or STABLE."
  type        = string
  default     = "REGULAR"

  validation {
    condition     = contains(["RAPID", "REGULAR", "STABLE"], var.release_channel)
    error_message = "release_channel must be RAPID, REGULAR or STABLE."
  }
}

variable "maintenance_window" {
  description = "Recurring window for automatic upgrades, in UTC. Default: Sunday 02:00-06:00."
  type = object({
    start_time = string
    end_time   = string
    recurrence = string
  })
  default = {
    start_time = "2026-01-04T02:00:00Z"
    end_time   = "2026-01-04T06:00:00Z"
    recurrence = "FREQ=WEEKLY;BYDAY=SU"
  }
}

variable "deletion_protection" {
  description = "Block terraform destroy of the cluster. Keep true outside test environments."
  type        = bool
  default     = true
}

# ---------------------------------------------------------------------------------------------------------------------
# Cluster features
# ---------------------------------------------------------------------------------------------------------------------

variable "addons" {
  description = "Cluster add-ons. Defaults match the current test management cluster."
  type = object({
    horizontal_pod_autoscaling = optional(bool, true)
    http_load_balancing        = optional(bool, true)
    gce_pd_csi_driver          = optional(bool, true)
    filestore_csi_driver       = optional(bool, false)
    dns_cache                  = optional(bool, true)
    gcs_fuse_csi_driver        = optional(bool, false)
  })
  default = {}
}

variable "network_policy_enabled" {
  description = "Enforce Kubernetes NetworkPolicy. Changing it on an existing cluster recreates every node."
  type        = bool
  default     = true
}

variable "network_policy_provider" {
  description = "Network policy provider when network_policy_enabled is true."
  type        = string
  default     = "CALICO"
}

variable "gateway_api_channel" {
  description = "Gateway API on the cluster: CHANNEL_STANDARD or CHANNEL_DISABLED. null leaves it unset (off). GKE installs and manages the Gateway API CRDs."
  type        = string
  default     = null

  validation {
    condition     = contains(["CHANNEL_STANDARD", "CHANNEL_DISABLED"], coalesce(var.gateway_api_channel, "CHANNEL_DISABLED"))
    error_message = "gateway_api_channel must be CHANNEL_STANDARD, CHANNEL_DISABLED or null."
  }
}

variable "security_posture" {
  description = "Security posture mode (DISABLED, BASIC, ENTERPRISE) and vulnerability scanning mode (VULNERABILITY_DISABLED, VULNERABILITY_BASIC, VULNERABILITY_ENTERPRISE)."
  type = object({
    mode               = optional(string, "BASIC")
    vulnerability_mode = optional(string, "VULNERABILITY_DISABLED")
  })
  default = {}

  validation {
    condition     = contains(["DISABLED", "BASIC", "ENTERPRISE"], var.security_posture.mode)
    error_message = "security_posture.mode must be DISABLED, BASIC or ENTERPRISE."
  }

  validation {
    condition     = contains(["VULNERABILITY_DISABLED", "VULNERABILITY_BASIC", "VULNERABILITY_ENTERPRISE"], var.security_posture.vulnerability_mode)
    error_message = "security_posture.vulnerability_mode must be VULNERABILITY_DISABLED, VULNERABILITY_BASIC or VULNERABILITY_ENTERPRISE."
  }
}

variable "enable_managed_prometheus" {
  description = "Google Cloud Managed Service for Prometheus. Billed per sample ingested."
  type        = bool
  default     = true
}

variable "logging_enabled_components" {
  description = "Log components sent to Cloud Logging."
  type        = list(string)
  default     = ["SYSTEM_COMPONENTS", "WORKLOADS"]
}

variable "monitoring_enabled_components" {
  description = "Metric components sent to Cloud Monitoring."
  type        = list(string)
  default     = ["SYSTEM_COMPONENTS"]
}

variable "resource_labels" {
  description = "Labels on the cluster resource. Required and non-empty: every cluster must carry ownership and cost labels."
  type        = map(string)

  validation {
    condition     = length(var.resource_labels) > 0
    error_message = "resource_labels must not be empty."
  }
}

# ---------------------------------------------------------------------------------------------------------------------
# Node pools
# ---------------------------------------------------------------------------------------------------------------------

variable "node_pools" {
  description = <<-EOT
    Node pools, keyed by pool name. The key is used as the pool name as-is; GKE cannot rename a
    pool, so changing a key replaces that pool. Counts are cluster-wide (total), not per zone.

    At least one pool must have no taints: GKE's system pods (kube-dns, konnectivity-agent) cannot
    tolerate custom taints and will not schedule otherwise. The name "all" is reserved by the
    Google module for settings that apply to every pool.
  EOT
  type = map(object({
    machine_type    = string
    node_locations  = optional(list(string), [])
    min_count       = number
    max_count       = number
    location_policy = optional(string, "BALANCED")
    disk_size_gb    = optional(number, 100)
    disk_type       = optional(string, "pd-balanced")
    image_type      = optional(string, "COS_CONTAINERD")
    spot            = optional(bool, false)

    # Nodes per zone when the pool is created. Null: enough to reach min_count across
    # node_locations. GKE ignores it after creation.
    initial_node_count = optional(number)

    auto_repair     = optional(bool, true)
    auto_upgrade    = optional(bool, true)
    max_surge       = optional(number, 1)
    max_unavailable = optional(number, 0)

    enable_secure_boot          = optional(bool, true)
    enable_integrity_monitoring = optional(bool, true)

    # GPUs per node, e.g. nvidia-l4 on g2 machines. 0: no GPU. GKE installs the driver and taints
    # the nodes nvidia.com/gpu=present:NoSchedule.
    accelerator_type   = optional(string, "")
    accelerator_count  = optional(number, 0)
    gpu_driver_version = optional(string, "LATEST")

    labels = optional(map(string), {})
    taints = optional(list(object({
      key    = string
      value  = string
      effect = string
    })), [])
  }))

  validation {
    condition     = length(var.node_pools) > 0
    error_message = "At least one node pool is required; the default pool is always removed."
  }

  validation {
    condition     = alltrue([for p in var.node_pools : p.min_count <= p.max_count])
    error_message = "Each pool's min_count must be less than or equal to max_count."
  }

  # Every allowed release_channel enrolls the cluster in a release channel, and GKE does not
  # allow node auto-upgrade to be turned off for enrolled clusters.
  validation {
    condition     = alltrue([for p in var.node_pools : p.auto_upgrade])
    error_message = "auto_upgrade must be true: the cluster is always in a release channel, where GKE requires node auto-upgrade."
  }

  # GKE taints GPU nodes nvidia.com/gpu=present:NoSchedule when the cluster also has non-GPU
  # pools, so an untainted GPU pool does not count. In a GPU-only cluster GKE adds no such taint.
  validation {
    condition = (
      anytrue([for p in var.node_pools : length(p.taints) == 0 && p.accelerator_count == 0]) ||
      alltrue([for p in var.node_pools : p.accelerator_count > 0 && length(p.taints) == 0])
    )
    error_message = "At least one non-GPU node pool must have no taints: GKE system pods would have nowhere to run."
  }

  validation {
    condition     = alltrue([for p in var.node_pools : p.accelerator_count >= 0 && floor(p.accelerator_count) == p.accelerator_count])
    error_message = "accelerator_count must be a whole number, 0 or above."
  }

  validation {
    condition     = alltrue([for p in var.node_pools : p.accelerator_count == 0 || p.accelerator_type != ""])
    error_message = "accelerator_type is required when accelerator_count is above 0."
  }

  validation {
    condition     = alltrue([for p in var.node_pools : contains(["DEFAULT", "LATEST", "INSTALLATION_DISABLED"], p.gpu_driver_version)])
    error_message = "gpu_driver_version must be DEFAULT, LATEST or INSTALLATION_DISABLED."
  }

  # The Google module merges the "all" entry of its per-pool label and taint maps into every
  # pool, so a pool with that name would push its labels and taints onto the whole cluster.
  validation {
    condition     = !contains(keys(var.node_pools), "all")
    error_message = "\"all\" is reserved and cannot be used as a node pool name."
  }
}
