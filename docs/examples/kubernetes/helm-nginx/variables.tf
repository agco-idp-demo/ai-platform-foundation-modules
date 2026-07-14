variable "kubeconfig_path" {
  description = "Path to kubeconfig file."
  type        = string
}

variable "namespace" {
  description = "Namespace for nginx deployment."
  type        = string
  default     = "ai-platform"
}
