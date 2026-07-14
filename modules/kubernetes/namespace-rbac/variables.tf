variable "create" {
  description = "Controls whether namespace resources are created."
  type        = bool
  default     = true
}

variable "namespace" {
  description = "Kubernetes namespace to create."
  type        = string

  validation {
    condition     = length(var.namespace) > 0
    error_message = "namespace must not be empty."
  }
}

variable "labels" {
  description = "Labels to apply to the namespace."
  type        = map(string)
  default     = {}
}
