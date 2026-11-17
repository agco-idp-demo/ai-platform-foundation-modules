variable "project_id" {
  description = "Project the policy is created in."
  type        = string
}

variable "name" {
  description = "Policy name. ForceNew."
  type        = string

  validation {
    condition     = can(regex("^[a-z]([-a-z0-9]{0,61}[a-z0-9])?$", var.name))
    error_message = "name must be 1-63 characters of lowercase letters, digits and -, start with a letter and not end with -."
  }
}

variable "description" {
  description = "Policy description."
  type        = string
  default     = null
}

variable "default_rule_action" {
  description = "Action of the lowest-priority rule that matches everything: allow, or deny(403), deny(404) or deny(502)."
  type        = string
  default     = "allow"

  validation {
    condition     = contains(["allow", "deny(403)", "deny(404)", "deny(502)"], var.default_rule_action)
    error_message = "default_rule_action must be allow, deny(403), deny(404) or deny(502)."
  }
}

variable "waf_rules" {
  description = "Preconfigured WAF rule sets, keyed by rule name. preview true only logs matches."
  type = map(object({
    priority          = number
    target_rule_set   = string
    sensitivity_level = optional(number, 1)
    action            = optional(string, "deny(403)")
    preview           = optional(bool, true)
    description       = optional(string)
  }))
  default = {}

  validation {
    condition     = alltrue([for rule in values(var.waf_rules) : rule.sensitivity_level >= 0 && rule.sensitivity_level <= 4])
    error_message = "waf_rules sensitivity_level must be between 0 and 4."
  }
}

variable "ip_rules" {
  description = "Rules on source IP ranges, keyed by rule name. Up to 10 ranges per rule."
  type = map(object({
    priority      = number
    action        = string
    src_ip_ranges = list(string)
    preview       = optional(bool, false)
    description   = optional(string)
  }))
  default = {}

  validation {
    condition     = alltrue([for rule in values(var.ip_rules) : length(rule.src_ip_ranges) > 0 && length(rule.src_ip_ranges) <= 10])
    error_message = "Each ip_rules entry needs 1 to 10 src_ip_ranges."
  }
}

variable "adaptive_protection" {
  description = "Cloud Armor Adaptive Protection (layer 7 DDoS detection). Global policies only."
  type        = bool
  default     = false
}

variable "log_level" {
  description = "Request logging detail: NORMAL or VERBOSE."
  type        = string
  default     = "NORMAL"

  validation {
    condition     = contains(["NORMAL", "VERBOSE"], var.log_level)
    error_message = "log_level must be NORMAL or VERBOSE."
  }
}

variable "labels" {
  description = "Labels on the policy."
  type        = map(string)
  default     = {}
}
