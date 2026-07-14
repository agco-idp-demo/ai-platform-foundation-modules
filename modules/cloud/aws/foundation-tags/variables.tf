variable "global_tags" {
  description = "Tags applied to all resources."
  type        = map(string)
  default     = {}
}

variable "resource_tags" {
  description = "Resource-specific tags that override global tags."
  type        = map(string)
  default     = {}
}

variable "required_keys" {
  description = "Tag keys that must exist in merged tags."
  type        = list(string)
  default     = ["owner", "environment", "cost_center"]

  validation {
    condition     = length(var.required_keys) > 0
    error_message = "required_keys must not be empty."
  }
}
