variable "global_labels" {
  description = "Labels applied to all resources."
  type        = map(string)
  default     = {}
}

variable "resource_labels" {
  description = "Resource-specific labels that override global labels."
  type        = map(string)
  default     = {}
}

variable "required_keys" {
  description = "Label keys that must exist in merged labels."
  type        = list(string)
  default     = ["owner", "environment", "cost_center"]
}
