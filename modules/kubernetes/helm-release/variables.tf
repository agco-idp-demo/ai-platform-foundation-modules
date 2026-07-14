variable "create" {
  description = "Controls whether the Helm release is created."
  type        = bool
  default     = true
}

variable "release_name" {
  description = "Helm release name."
  type        = string
}

variable "namespace" {
  description = "Kubernetes namespace for the release."
  type        = string
}

variable "repository" {
  description = "Helm chart repository URL."
  type        = string
}

variable "chart" {
  description = "Helm chart name."
  type        = string
}

variable "chart_version" {
  description = "Pinned chart version."
  type        = string
}

variable "values_yaml" {
  description = "List of YAML values documents passed to helm release."
  type        = list(string)
  default     = []
}

variable "atomic" {
  description = "If true, process rolls back changes on failed install/upgrade."
  type        = bool
  default     = true
}

variable "timeout_seconds" {
  description = "Time in seconds to wait for any individual kubernetes operation."
  type        = number
  default     = 600
}

variable "cleanup_on_fail" {
  description = "Allow deletion of new resources on failed release."
  type        = bool
  default     = true
}
