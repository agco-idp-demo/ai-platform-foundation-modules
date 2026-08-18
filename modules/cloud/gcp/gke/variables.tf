variable "project" {
  description = "GCP project ID"
  type        = string
}

variable "region" {
  description = "Region of the deployment"
  type        = string
}

variable "environment" {
  description = "type of environment GKE is getting created in"
  type        = string
}

variable "gke_cluster_name" {
  description = "Name of the GKE cluster"
  type        = string
}

variable "cluster_autoscaling" {
  description = "Node auto-provisioning. Omit resource_limits to send none."
  type = object({
    enable              = optional(bool, false)
    autoscaling_profile = optional(string, "BALANCED")
    resource_limits = optional(list(object({
      resource_type = string
      minimum       = number
      maximum       = number
    })), [])
  })
  default = {}
}

variable "services_secondary_range_name" {
  description = "Name of the subnet secondary IP range for Services. Null lets GKE manage the range."
  type        = string
  default     = null
}

variable "addons" {
  description = "GKE addons to enable."
  type = object({
    horizontal_pod_autoscaling = optional(bool, true)
    filestore_csi_driver       = optional(bool, true)
    network_policy             = optional(bool, false)
  })
  default = {}
}

variable "network_name" {
  description = "Self link of the Shared VPC"
  type        = string
}

variable "subnet_name" {
  description = "Self link of the project subnet created in the Shared VPC"
  type        = string
}

variable "enable_private_nodes" {
  type = bool
}

variable "enable_private_endpoint" {
  type = bool
}

variable "service_account_email" {
  description = "Email of the service account to be used by GKE nodes"
  type        = string
}

variable "logging_component_config" {
  description = "Logging component config for GKE cluster"
  type        = list(string)
  default     = ["SYSTEM_COMPONENTS", "WORKLOADS"]
}

variable "monitoring_component_config" {
  description = "Monitoring component config for GKE cluster"
  type        = list(string)
  default     = ["SYSTEM_COMPONENTS"]
}

variable "secondary_range_name" {
  type        = string
  description = "Name of secondary IP range"
}

variable "enable_managed_prometheus" {
  description = "Enable managed Prometheus"
  type        = bool
  default     = true
}

variable "master_authorized_networks" {
  description = <<-EOT
    CIDR blocks allowed to reach the cluster control plane. An empty list emits no
    master_authorized_networks_config block, which leaves the endpoint reachable from
    any address. Populating this will lock out any CI runner whose egress IP is not
    listed — see README before setting it.
  EOT
  type = list(object({
    cidr_block   = string
    display_name = optional(string)
  }))
  default = []
}

variable "gcp_public_cidrs_access_enabled" {
  description = "Allow Google Cloud public IP ranges to reach the control plane. Only read when master_authorized_networks is non-empty."
  type        = bool
  default     = null
}

variable "network_policy_enabled" {
  description = "Enable NetworkPolicy enforcement. Requires addons.network_policy = true. Enabling this rolls every node pool."
  type        = bool
  default     = false
}

variable "network_policy_provider" {
  description = "NetworkPolicy provider. Only read when network_policy_enabled is true."
  type        = string
  default     = "CALICO"
}

variable "datapath_provider" {
  description = <<-EOT
    Datapath: ADVANCED_DATAPATH for Dataplane V2 (NetworkPolicy built in, do not also set
    network_policy_enabled), or LEGACY_DATAPATH. Null uses the GKE default.
    WARNING: changing this on an existing cluster forces the cluster to be recreated.
  EOT
  type        = string
  default     = null
}

variable "release_channel" {
  description = "GKE release channel: RAPID, REGULAR, or STABLE. Null omits the block, leaving the cluster's channel as-is."
  type        = string
  default     = null
}

variable "deletion_protection" {
  description = "When true, terraform destroy on this cluster fails. Terraform-side guard only; GKE has no equivalent API field."
  type        = bool
  default     = true
}

variable "maintenance_policy" {
  description = <<-EOT
    When GKE may run automatic maintenance. Set either daily_maintenance_window or
    recurring_window, not both. Times are RFC3339/UTC; recurrence is an RFC5545 RRULE.
    Null means no window — GKE may run maintenance at any time.
  EOT
  type = object({
    daily_maintenance_window = optional(object({
      start_time = string
    }))
    recurring_window = optional(object({
      start_time = string
      end_time   = string
      recurrence = string
    }))
  })
  default = null
}

variable "resource_labels" {
  description = "Labels applied to the cluster resource."
  type        = map(string)
  default     = {}
}

variable "node_pool" {
  description = "Node pools to create. The map key becomes the pool name suffix."
  type = map(object({
    node_count           = optional(number)
    node_locations       = optional(list(string))
    enable_private_nodes = optional(bool)

    autoscaling = optional(object({
      min_node_count       = optional(number)
      max_node_count       = optional(number)
      total_min_node_count = optional(number)
      total_max_node_count = optional(number)
      location_policy      = optional(string)
    }))

    management = optional(object({
      auto_repair  = optional(bool, true)
      auto_upgrade = optional(bool, true)
    }), {})

    upgrade_settings = optional(object({
      max_surge       = optional(number, 1)
      max_unavailable = optional(number, 0)
    }), {})

    node_config = object({
      machine_type    = string
      disk_size_gb    = optional(number)
      disk_type       = optional(string)
      image_type      = optional(string)
      spot            = optional(bool)
      labels          = optional(map(string), {})
      tags            = optional(list(string), [])
      metadata        = optional(map(string))
      service_account = optional(string)
      oauth_scopes    = optional(list(string), ["https://www.googleapis.com/auth/cloud-platform"])

      workload_metadata_mode      = optional(string, "GKE_METADATA")
      enable_secure_boot          = optional(bool, true)
      enable_integrity_monitoring = optional(bool, true)

      taints = optional(list(object({
        key    = string
        value  = string
        effect = string
      })), [])

      guest_accelerator = optional(object({
        type               = string
        count              = number
        gpu_driver_version = optional(string, "LATEST")
      }))
    })
  }))
}

