variable "namespace" {
  description = "Namespace of the Services. Must exist."
  type        = string
}

variable "services" {
  description = "Services keyed by name. address is the IPv4 the Service forwards to; target_port defaults to port; app_protocol is set on the EndpointSlice port."
  type = map(object({
    address      = string
    port         = number
    target_port  = optional(number)
    port_name    = optional(string, "http")
    protocol     = optional(string, "TCP")
    app_protocol = optional(string, "http")
  }))

  validation {
    condition     = length(var.services) > 0
    error_message = "services must contain at least one entry."
  }

  validation {
    condition     = alltrue([for name in keys(var.services) : can(regex("^[a-z]([-a-z0-9]{0,61}[a-z0-9])?$", name))])
    error_message = "Each service name must be a DNS-1035 label: lowercase letters, digits and -, starting with a letter."
  }

  validation {
    condition     = alltrue([for service in values(var.services) : can(cidrhost("${service.address}/32", 0))])
    error_message = "Each address must be an IPv4 address."
  }

  validation {
    condition     = alltrue([for service in values(var.services) : service.port >= 1 && service.port <= 65535 && coalesce(service.target_port, service.port) >= 1 && coalesce(service.target_port, service.port) <= 65535])
    error_message = "port and target_port must be between 1 and 65535."
  }

  validation {
    condition     = alltrue([for service in values(var.services) : contains(["TCP", "UDP"], service.protocol)])
    error_message = "protocol must be TCP or UDP."
  }
}

variable "labels" {
  description = "Labels on the Services and EndpointSlices."
  type        = map(string)
  default     = {}
}
