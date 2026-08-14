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

/* variable "gke_instance_type" {
  description = "Type of instance using which GKE nodes will be created"
  type        = string
} */

variable "cluster_autoscaling" {
  description = "Configuration for the GKE cluster autoscaling"
  type = object({
    enable              = bool
    autoscaling_profile = string
  })
}

variable "cpu_limits" {
  description = "Configuration for the GKE cluster cpu limits"
  type = object({
    type = string
    min  = number
    max  = number
  })
}

variable "memory_limits" {
  description = "Configuration for the GKE cluster memory limits"
  type = object({
    type = string
    min  = number
    max  = number
  })
}

variable "is_hpa_disabled" {
  description = "Disable HPA"
  type        = bool
}

variable "is_filestore_csi_driver_enabled" {
  description = "Enable Filestore CSI Driver"
  type        = bool
  default     = true
}

/* variable "node_count" {
  description = "Initial number of nodes to be created on the GKE cluster"
  type        = number
} */

/* variable "min_node_count" {
  description = "Min number of nodes to be created on the GKE cluster"
  type        = number
  default     = 1
}

variable "max_node_count" {
  description = "Max number of nodes to be created on the GKE cluster"
  type        = number
  default     = 1
}

variable "gke_disk_size" {
  description = "Disk size for the gke cluster"
  type        = number
} */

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

variable "tags" {
  description = "A map of common tags for all resources"
  type        = map(string)
}

variable "service_account_email" {
  description = "Email of the service account to be used by GKE nodes"
  type        = string
}

variable "logging_component_config" {
  description = "Logging component config for GKE cluster"
  type = list(string)
  default = ["SYSTEM_COMPONENTS", "WORKLOADS"]
}

variable "monitoring_component_config" {
  description = "Monitoring component config for GKE cluster"
  type = list(string)
  default = ["SYSTEM_COMPONENTS"]
}

############### System Nodepool Variables ###############

variable "system_pool_node_count" {
  description = "Number of nodes in System Pool"
  type        = number
  default     = 2
}

variable "system_pool_instance_type" {
  description = "Type of instance System Node Pool will have"
  type        = string
  default     = "e2-standard-2"
}

variable "system_pool_disk_size" {
  description = "Disk Size of System Node Pool nodes"
  type        = number
  default     = 50
}

variable "stateful_pool_node_count" {
  type    = number
  default = 3 # dev: 1, prod: 3
}

variable "stateful_pool_machine_type" {
  type    = string
  default = "e2-standard-4"
}

variable "stateful_pool_disk_size" {
  type    = number
  default = 200
}

variable "secondary_range_name" {
  type        = string
  description = "Name of secondary IP range"
}

variable "gke_network_tags" {
  description = "Network tags to apply to GKE node pools"
  type        = list(string)
  default     = []
}

# GPU Node Pool Variables
/* variable "node_pool" {
  description = "Map of node pools to be created in the GKE cluster"
  type        = map(any) */
  /* default = {
    l4-gpu = {
      node_locations = ["europe-west3-b"]
      autoscaling = {
        min_node_count  = 0
        max_node_count  = 3
        location_policy = "ANY"
      }
      node_config = {
        disk_size_gb = 100
        disk_type    = "pd-ssd"
        spot         = false
        machine_type = "g2-standard-8"
      }
      guest_accelerator = {
        type  = "nvidia-l4"
        count = 1
      }
      gpu_driver_installation_config = {
        gpu_driver_version = "LATEST"
      }
    },
    t4-gpu = {
      node_locations = ["europe-west3-b"]
      autoscaling = {
        min_node_count  = 0
        max_node_count  = 3
        location_policy = "ANY"
      }
      node_config = {
        disk_size_gb = 100
        disk_type    = "pd-ssd"
        spot         = false
        machine_type = "n1-standard-8"
      }
      guest_accelerator = {
        type  = "nvidia-tesla-t4"
        count = 1
      }
      gpu_driver_installation_config = {
        gpu_driver_version = "LATEST"
      }
    }
  } */
#}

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

