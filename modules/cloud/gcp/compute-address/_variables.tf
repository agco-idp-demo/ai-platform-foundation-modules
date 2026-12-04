variable "project_id" {
  description = "Project the addresses are created in."
  type        = string
}

variable "region" {
  description = "Region of regional addresses. Ignored when global is true."
  type        = string
  default     = "europe-west3"
}

variable "addresses" {
  description = "Addresses to reserve, keyed by name. address pins a specific IP; left out, GCP picks a free one. ForceNew."
  type = map(object({
    address     = optional(string)
    description = optional(string)
  }))

  validation {
    condition     = length(var.addresses) > 0
    error_message = "addresses must contain at least one entry."
  }

  validation {
    condition     = alltrue([for name in keys(var.addresses) : can(regex("^[a-z]([-a-z0-9]{0,61}[a-z0-9])?$", name))])
    error_message = "Each address name must be 1-63 characters of lowercase letters, digits and -, start with a letter and not end with -."
  }
}

variable "address_type" {
  description = "INTERNAL (an IP in a subnet) or EXTERNAL. ForceNew."
  type        = string
  default     = "INTERNAL"

  validation {
    condition     = contains(["INTERNAL", "EXTERNAL"], var.address_type)
    error_message = "address_type must be INTERNAL or EXTERNAL."
  }
}

variable "global" {
  description = "Reserve global addresses (external HTTPS load balancers) instead of regional ones. Only with address_type EXTERNAL. ForceNew."
  type        = bool
  default     = false

  validation {
    condition     = !var.global || var.address_type == "EXTERNAL"
    error_message = "global addresses are only supported with address_type EXTERNAL."
  }
}

variable "subnetwork" {
  description = "Self link of the subnet for INTERNAL addresses. For a Shared VPC use the host project's subnet self link. ForceNew."
  type        = string
  default     = ""

  validation {
    condition     = var.address_type != "INTERNAL" || startswith(var.subnetwork, "https://www.googleapis.com/compute/v1/projects/")
    error_message = "subnetwork must be a full subnet self link when address_type is INTERNAL."
  }
}

variable "purpose" {
  description = "Purpose of INTERNAL addresses: GCE_ENDPOINT (VMs and internal load balancers) or SHARED_LOADBALANCER_VIP (one IP on several internal forwarding rules). ForceNew."
  type        = string
  default     = "GCE_ENDPOINT"

  validation {
    condition     = contains(["GCE_ENDPOINT", "SHARED_LOADBALANCER_VIP"], var.purpose)
    error_message = "purpose must be GCE_ENDPOINT or SHARED_LOADBALANCER_VIP."
  }
}

variable "network_tier" {
  description = "Network tier of regional EXTERNAL addresses: PREMIUM or STANDARD. ForceNew."
  type        = string
  default     = "PREMIUM"

  validation {
    condition     = contains(["PREMIUM", "STANDARD"], var.network_tier)
    error_message = "network_tier must be PREMIUM or STANDARD."
  }
}

variable "ip_version" {
  description = "IP version of global addresses: IPV4 or IPV6. ForceNew."
  type        = string
  default     = "IPV4"

  validation {
    condition     = contains(["IPV4", "IPV6"], var.ip_version)
    error_message = "ip_version must be IPV4 or IPV6."
  }
}

variable "labels" {
  description = "Labels on regional addresses."
  type        = map(string)
  default     = {}
}
