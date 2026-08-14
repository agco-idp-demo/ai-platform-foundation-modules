variable "project" {
  description = "GCP project ID"
  type        = string
}

variable "region" {
  description = "Region of the deployment"
  type        = string
}

variable "zone" {
  description = "Zone of the deployment"
  type        = string
  default     = "a"
}

variable "filestore_network_name" {
  description = "Name of the Filestore network"
  type        = string
}

variable "filestore_name" {
  description = "Name of the Filestore instance"
  type        = string
}

variable "filestore_tier" {
  description = "Tier of the Filestore instance"
  type        = string
  default     = "STANDARD"
}

variable "filestore_capacity_gb" {
  description = "Capacity of the Filestore instance in GB"
  type        = number
  default     = 1024
}

variable "filestore_share_name" {
  description = "Name of the Filestore share"
  type        = string
  default     = "shared"
}

variable "filestore_network_mode" {
  description = "Network mode of the Filestore instance"
  type        = string
  default     = "PRIVATE_SERVICE_CONNECT"
}