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

variable "gke_instance_type" {
  description = "Type of instance using which GKE nodes will be created"
  type        = string
}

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

variable "node_count" {
  description = "Initial number of nodes to be created on the GKE cluster"
  type        = number
}

variable "min_node_count" {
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

variable "tags" {
  description = "A map of common tags for all resources"
  type        = map(string)
}

variable "service_account_email" {
  description = "Email of the service account to be used by GKE nodes"
  type        = string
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
