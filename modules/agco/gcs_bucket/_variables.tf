variable "project_id" {
  description = "Project the bucket is created in."
  type        = string
}

variable "name" {
  description = "Bucket name. Globally unique. ForceNew: changing it destroys and recreates the bucket."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9_-]{1,61}[a-z0-9]$", var.name)) && !startswith(var.name, "goog")
    error_message = "name must be 3-63 characters of lowercase letters, digits, - and _, start and end with a letter or digit, and not start with goog."
  }
}

variable "location" {
  description = "Bucket location. Regional by default, matching the clusters. ForceNew."
  type        = string
  default     = "europe-west3"
}

variable "storage_class" {
  description = "Default storage class."
  type        = string
  default     = "STANDARD"

  validation {
    condition     = contains(["STANDARD", "NEARLINE", "COLDLINE", "ARCHIVE"], var.storage_class)
    error_message = "storage_class must be STANDARD, NEARLINE, COLDLINE or ARCHIVE."
  }
}

variable "labels" {
  description = "Bucket labels."
  type        = map(string)

  validation {
    condition     = length(var.labels) > 0
    error_message = "labels must not be empty."
  }
}

variable "force_destroy" {
  description = "Allow destroying the bucket while it still holds objects."
  type        = bool
  default     = false
}

variable "versioning_enabled" {
  description = "Keep noncurrent object versions. Pair with a lifecycle rule that deletes them."
  type        = bool
  default     = false
}

variable "soft_delete_retention_days" {
  description = "Days deleted objects stay recoverable. 0 turns soft delete off; otherwise 7 to 90."
  type        = number
  default     = 0

  validation {
    condition     = var.soft_delete_retention_days == 0 || (var.soft_delete_retention_days >= 7 && var.soft_delete_retention_days <= 90)
    error_message = "soft_delete_retention_days must be 0, or between 7 and 90."
  }
}

variable "retention_policy" {
  description = "Minimum time objects are kept before they can be deleted or replaced, in days. A locked policy can never be removed or shortened."
  type = object({
    retention_period_days = number
    is_locked             = optional(bool, false)
  })
  default = null

  validation {
    condition     = var.retention_policy == null ? true : var.retention_policy.retention_period_days > 0
    error_message = "retention_policy.retention_period_days must be above 0."
  }
}

variable "lifecycle_rules" {
  description = "Lifecycle rules, in the shape of the Google module's lifecycle_rules."
  type = list(object({
    action = object({
      type          = string
      storage_class = optional(string)
    })
    condition = object({
      age                        = optional(number)
      send_age_if_zero           = optional(bool)
      created_before             = optional(string)
      with_state                 = optional(string)
      matches_storage_class      = optional(string)
      matches_prefix             = optional(string)
      matches_suffix             = optional(string)
      num_newer_versions         = optional(number)
      custom_time_before         = optional(string)
      days_since_custom_time     = optional(number)
      days_since_noncurrent_time = optional(number)
      noncurrent_time_before     = optional(string)
    })
  }))
  default = []

  validation {
    condition     = alltrue([for rule in var.lifecycle_rules : contains(["Delete", "SetStorageClass", "AbortIncompleteMultipartUpload"], rule.action.type)])
    error_message = "lifecycle_rules action.type must be Delete, SetStorageClass or AbortIncompleteMultipartUpload."
  }

  validation {
    condition     = alltrue([for rule in var.lifecycle_rules : rule.action.type != "SetStorageClass" || rule.action.storage_class != null])
    error_message = "lifecycle_rules action.storage_class is required when action.type is SetStorageClass."
  }
}

variable "iam_members" {
  description = "Bucket IAM bindings as role and member."
  type = list(object({
    role   = string
    member = string
  }))
  default = []

  validation {
    condition     = alltrue([for binding in var.iam_members : !contains(["allUsers", "allAuthenticatedUsers"], binding.member)])
    error_message = "iam_members must not grant allUsers or allAuthenticatedUsers."
  }

  validation {
    condition     = alltrue([for binding in var.iam_members : startswith(binding.role, "roles/") || startswith(binding.role, "projects/") || startswith(binding.role, "organizations/")])
    error_message = "iam_members role must be a predefined (roles/...) or custom role."
  }
}

variable "workload_identity_access" {
  description = "Kubernetes service accounts granted a role on the bucket through Workload Identity Federation for GKE. cluster_project_id is the project of the GKE cluster; it defaults to project_id."
  type = list(object({
    namespace          = string
    service_account    = string
    role               = string
    cluster_project_id = optional(string)
  }))
  default = []

  validation {
    condition     = alltrue([for access in var.workload_identity_access : access.namespace != "" && access.service_account != ""])
    error_message = "workload_identity_access namespace and service_account must not be empty."
  }

  validation {
    condition     = alltrue([for access in var.workload_identity_access : startswith(access.role, "roles/")])
    error_message = "workload_identity_access role must be a predefined role (roles/...)."
  }
}
