variable "project_id" {
  description = "GCP project ID that holds the load balancer and the Cloud Run services."
  type        = string
}

variable "name" {
  description = "Prefix for every resource the module creates."
  type        = string

  # Capped at 30 so the longest derived name (the certificate's name_prefix, limited
  # to 37 characters by the provider) still fits.
  validation {
    condition     = can(regex("^[a-z]([-a-z0-9]{0,28}[a-z0-9])?$", var.name))
    error_message = "name must be 1-30 characters of lowercase letters, digits and hyphens, starting with a letter and not ending with a hyphen."
  }
}

variable "region" {
  description = "Default region of the Cloud Run services. Used for the serverless NEGs unless a backend sets its own region."
  type        = string
}

variable "backends" {
  description = "Cloud Run services to put behind the load balancer, keyed by a short backend name."
  type = map(object({
    service_name    = string
    region          = optional(string)
    enable_cdn      = optional(bool, false)
    security_policy = optional(string)
    log_sample_rate = optional(number, 1.0)
    enable_iap      = optional(bool, false)
  }))

  validation {
    condition     = length(var.backends) > 0
    error_message = "backends must contain at least one Cloud Run service."
  }

  validation {
    condition     = alltrue([for k in keys(var.backends) : can(regex("^[a-z]([-a-z0-9]{0,18}[a-z0-9])?$", k))])
    error_message = "backends keys must be 1-20 characters of lowercase letters, digits and hyphens, starting with a letter."
  }

  validation {
    condition     = alltrue([for b in values(var.backends) : b.log_sample_rate >= 0 && b.log_sample_rate <= 1])
    error_message = "log_sample_rate must be between 0 and 1."
  }
}

variable "default_backend" {
  description = "Key of var.backends that receives traffic no host rule matches. Defaults to the first key in sorted order."
  type        = string
  default     = null

  validation {
    condition     = var.default_backend == null || contains(keys(var.backends), coalesce(var.default_backend, "-"))
    error_message = "default_backend must be a key of var.backends."
  }
}

variable "host_rules" {
  description = "Optional host and path routing. Each rule sends the listed hosts to a backend, with optional path overrides."
  type = list(object({
    hosts   = list(string)
    backend = string
    path_rules = optional(list(object({
      paths   = list(string)
      backend = string
    })), [])
  }))
  default = []

  validation {
    condition = alltrue(flatten([
      for r in var.host_rules : concat(
        [contains(keys(var.backends), r.backend)],
        [for p in r.path_rules : contains(keys(var.backends), p.backend)]
      )
    ]))
    error_message = "Every backend referenced in host_rules must be a key of var.backends."
  }
}

variable "enable_ssl" {
  description = "Serve HTTPS on port 443 with a custom certificate. When false the load balancer serves plain HTTP on port 80 and every SSL input is ignored."
  type        = bool
  default     = false
}

variable "ssl_certificates" {
  description = "Self links of existing google_compute_ssl_certificate resources to attach to the HTTPS proxy."
  type        = list(string)
  default     = []

  validation {
    condition     = !var.enable_ssl || length(var.ssl_certificates) > 0 || length(var.ssl_certificate_names) > 0 || var.ssl_certificate_pem != null
    error_message = "enable_ssl is true, so provide at least one of ssl_certificates, ssl_certificate_names or ssl_certificate_pem."
  }
}

variable "ssl_certificate_names" {
  description = "Names of existing global SSL certificates in var.project_id to attach to the HTTPS proxy. The module looks up their self links."
  type        = list(string)
  default     = []

  validation {
    condition     = alltrue([for n in var.ssl_certificate_names : can(regex("^[a-z]([-a-z0-9]{0,61}[a-z0-9])?$", n))])
    error_message = "ssl_certificate_names entries must be valid resource names: 1-63 lowercase letters, digits and hyphens, starting with a letter."
  }
}

variable "ssl_certificate_pem" {
  description = "PEM certificate chain and private key. When set and enable_ssl is true, the module creates the certificate. The private key is stored in Terraform state."
  type = object({
    certificate = string
    private_key = string
  })
  default   = null
  sensitive = true
}

variable "ssl_policy" {
  description = "Self link of an existing SSL policy. When null the module creates one from min_tls_version and ssl_profile."
  type        = string
  default     = null
}

variable "min_tls_version" {
  description = "Minimum TLS version for the module-created SSL policy."
  type        = string
  default     = "TLS_1_2"

  validation {
    condition     = contains(["TLS_1_0", "TLS_1_1", "TLS_1_2", "TLS_1_3"], var.min_tls_version)
    error_message = "min_tls_version must be TLS_1_0, TLS_1_1, TLS_1_2 or TLS_1_3."
  }
}

variable "ssl_profile" {
  description = "Profile for the module-created SSL policy."
  type        = string
  default     = "MODERN"

  validation {
    condition     = contains(["COMPATIBLE", "MODERN", "RESTRICTED"], var.ssl_profile)
    error_message = "ssl_profile must be COMPATIBLE, MODERN or RESTRICTED."
  }
}

variable "http_redirect" {
  description = "When enable_ssl is true, answer port 80 with a 301 redirect to HTTPS. Ignored when enable_ssl is false."
  type        = bool
  default     = true
}

variable "create_address" {
  description = "Reserve a global static IPv4 address for the load balancer. Ignored when address_name is set."
  type        = bool
  default     = false
}

variable "address" {
  description = "Existing global IPv4 address to use when create_address is false."
  type        = string
  default     = null

  # Without a fixed address the HTTP and HTTPS forwarding rules would each get a
  # different ephemeral IP.
  validation {
    condition     = var.create_address || var.address != null || var.address_name != null
    error_message = "Set address or address_name when create_address is false."
  }

  validation {
    condition     = var.address == null || var.address_name == null
    error_message = "Set either address or address_name, not both."
  }
}

variable "address_name" {
  description = "Name of an existing global address in var.project_id (e.g. \"my-lb-static-ip\"). When set, the module uses it instead of reserving a new one."
  type        = string
  default     = null
}

variable "labels" {
  description = "Labels applied to the address and forwarding rules."
  type        = map(string)
  default     = {}
}
