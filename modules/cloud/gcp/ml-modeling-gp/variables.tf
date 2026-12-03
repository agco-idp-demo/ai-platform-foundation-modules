# Copyright 2026 Google. This software is provided as-is, without warranty or
# representation for any use or purpose. Your use of it is subject to your
# agreement with Google.

variable "project_id" {
  type        = string
  description = "Target GCP project ID for the ML Modeling tenant."

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{4,28}[a-z0-9]$", var.project_id))
    error_message = "The project_id variable must be a valid GCP project ID (6-30 characters, lowercase letters, digits, and hyphens)."
  }
}

variable "gke_hub_project_id" {
  type        = string
  description = "GCP project ID hosting the shared central GKE cluster (shared-svc-cluster). Leave empty to skip GKE Workload Identity bindings."
  default     = ""
}

variable "tenant_namespace" {
  type        = string
  description = "Kubernetes namespace for the tenant workloads. Defaults to workspace-<project_id> if empty."
  default     = ""
}

variable "service_accounts" {
  type = list(object({
    account_id                      = string
    display_name                    = optional(string, "")
    description                     = optional(string, "")
    ksa_name                        = optional(string, "")
    permissions                     = optional(list(string), [])
    create_service_account          = optional(bool, true)
    allow_self_act_as               = optional(bool)
    github_wif_repositories         = optional(list(string), [])
    github_wif_allowed_environments = optional(list(string), [])
    impersonators                   = optional(list(string), [])
  }))
  description = "List of service account definitions, KSA names, project IAM permissions, optional adoption of pre-created SAs (create_service_account = false), self actAs (defaults true for ml-modeling-sa), Path 2b GitHub WIF repositories (optionally environment-scoped via github_wif_allowed_environments), and SA TokenCreator impersonators. ksa_name defaults to account_id when empty."
  default     = []

  validation {
    condition     = length(var.service_accounts) == length(distinct([for sa_config in var.service_accounts : sa_config.account_id]))
    error_message = "Each service account must have a unique account_id."
  }

  validation {
    condition = alltrue(flatten([
      for sa_config in var.service_accounts : [
        for repo in coalesce(sa_config.github_wif_repositories, []) : (
          repo != null ? (
            can(regex("^[a-zA-Z0-9]([a-zA-Z0-9-]{0,37}[a-zA-Z0-9])?/[a-zA-Z0-9._-]+$", trimspace(repo)))
            ? !contains([".", ".."], split("/", trimspace(repo))[1])
            : false
          ) : false
        )
      ]
    ]))
    error_message = "Each entry in service_accounts[*].github_wif_repositories must have the format '<owner>/<repo>' with a valid GitHub owner and repository name."
  }

  validation {
    condition = alltrue(flatten([
      for sa_config in var.service_accounts : [
        for env in coalesce(sa_config.github_wif_allowed_environments, []) :
        env != null ? can(regex("^[a-zA-Z0-9._-]{1,255}$", trimspace(env))) : false
      ]
    ]))
    error_message = "Each entry in service_accounts[*].github_wif_allowed_environments must be a non-empty GitHub Environment name (alphanumeric, dots, hyphens, or underscores, max 255 chars)."
  }

  validation {
    condition = alltrue(flatten([
      for sa_config in var.service_accounts : [
        for member in coalesce(sa_config.impersonators, []) :
        member != null ? can(regex("^(user|group|serviceAccount):[^\\s@]+@[^\\s@]+\\.[^\\s@]+$", trimspace(member))) : false
      ]
    ]))
    error_message = "Each entry in service_accounts[*].impersonators must be a valid IAM member principal (user:<email>, group:<email>, or serviceAccount:<email>)."
  }
}

variable "wif_project_number" {
  type        = string
  description = "GCP project number hosting the enterprise Workload Identity Pool used for GitHub Actions OIDC WIF bindings. Required (positive numeric string) whenever any service account configures github_wif_repositories; leave empty otherwise."
  default     = ""
  nullable    = false

  validation {
    condition = (
      trimspace(var.wif_project_number) == ""
      ? length(flatten([for sa_config in var.service_accounts : coalesce(sa_config.github_wif_repositories, [])])) == 0
      : can(regex("^[1-9][0-9]{0,18}$", trimspace(var.wif_project_number)))
    )
    error_message = "The wif_project_number variable must be a valid positive numeric GCP project number whenever any service account configures github_wif_repositories (or empty string when WIF is unused)."
  }
}

variable "wif_pool_id" {
  type        = string
  description = "Workload Identity Pool ID used for GitHub Actions OIDC WIF bindings."
  default     = "shared-pool"
  nullable    = false

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]{2,30}[a-z0-9]$", trimspace(var.wif_pool_id)))
    error_message = "The wif_pool_id variable must be a valid Workload Identity Pool ID."
  }
}

# --- Cloud Storage Bucket & Resource Labeling Configuration ---

variable "default_location" {
  type        = string
  description = "Default GCS location (region, dual-region, or multi-region) applied when a bucket does not specify a location."
  default     = "US"
  nullable    = false

  validation {
    condition     = length(trimspace(var.default_location)) > 0
    error_message = "The default_location must be a non-empty GCP region or multi-region string."
  }
}

variable "labels" {
  type        = map(string)
  description = "Module-level GCP labels merged onto all provisioned storage buckets and secrets (can be extended or overridden per resource)."
  default     = {}
  nullable    = false

  validation {
    condition = length(var.labels) <= 64 && alltrue([
      for label_key, label_value in var.labels :
      can(regex("^[a-z][a-z0-9_-]{0,62}$", label_key)) && can(regex("^[a-z0-9_-]{1,63}$", label_value))
    ])
    error_message = "All labels keys and values must adhere to GCP label formatting rules (at most 64 labels, non-empty lowercase alphanumeric, hyphens, and underscores)."
  }
}

variable "storage_buckets" {
  type = map(object({
    name                  = optional(string)
    location              = optional(string)
    storage_class         = optional(string, "STANDARD")
    force_destroy         = optional(bool, false)
    versioning_enabled    = optional(bool, false)
    retention_period_days = optional(number)
    retention_is_locked   = optional(bool, false)
    kms_key_name          = optional(string)
    labels                = optional(map(string), {})
    lifecycle_rules = optional(list(object({
      action = object({
        type          = string
        storage_class = optional(string)
      })
      condition = object({
        age                        = optional(number)
        created_before             = optional(string)
        with_state                 = optional(string)
        matches_storage_class      = optional(list(string))
        matches_prefix             = optional(list(string))
        matches_suffix             = optional(list(string))
        num_newer_versions         = optional(number)
        days_since_noncurrent_time = optional(number)
      })
    })), [])
  }))
  description = "Map of GCS bucket configurations keyed by logical bucket identifier. Defaults to an empty map."
  default     = {}
  nullable    = false

  # Enforce GCS bucket naming rules (RFC 1123 / GCS constraints, no reserved "goog"/"google" prefixes or substrings)
  # and ensure no two logical bucket keys resolve to the same global GCS bucket name.
  validation {
    condition = alltrue([
      for bucket_key, bucket_config in var.storage_buckets :
      can(regex("^[a-z0-9][a-z0-9._-]{1,61}[a-z0-9]$", bucket_key)) &&
      !strcontains(bucket_key, "google") &&
      !strcontains(bucket_key, "g00gle") &&
      can(regex("^[a-z0-9][a-z0-9._-]{1,61}[a-z0-9]$", coalesce(bucket_config.name, "${var.project_id}-${bucket_key}"))) &&
      !strcontains(coalesce(bucket_config.name, "${var.project_id}-${bucket_key}"), "..") &&
      !startswith(coalesce(bucket_config.name, "${var.project_id}-${bucket_key}"), "goog") &&
      !strcontains(coalesce(bucket_config.name, "${var.project_id}-${bucket_key}"), "google") &&
      !strcontains(coalesce(bucket_config.name, "${var.project_id}-${bucket_key}"), "g00gle")
      ]) && length(var.storage_buckets) == length(distinct([
        for bucket_key, bucket_config in var.storage_buckets : coalesce(bucket_config.name, "${var.project_id}-${bucket_key}")
    ]))
    error_message = "Bucket keys and effective bucket names must be unique, valid GCS bucket names (3-63 lowercase letters, numbers, hyphens, underscores, or dots; starting and ending with alphanumeric characters; not containing '..', 'google', or 'g00gle', or starting with 'goog')."
  }

  # Restrict bucket storage_class to standard GCP Cloud Storage tiers.
  validation {
    condition = alltrue([
      for bucket_key, bucket_config in var.storage_buckets :
      contains(["STANDARD", "NEARLINE", "COLDLINE", "ARCHIVE"], coalesce(bucket_config.storage_class, "STANDARD"))
    ])
    error_message = "Each bucket storage_class must be one of: STANDARD, NEARLINE, COLDLINE, ARCHIVE."
  }

  # GCP bucket retention policies require whole-day integers up to 24,855 days (~68 years),
  # and a retention lock cannot be enabled unless a retention period is actually defined.
  validation {
    condition = alltrue([
      for bucket_key, bucket_config in var.storage_buckets :
      coalesce(bucket_config.retention_period_days, 1) > 0 &&
      floor(coalesce(bucket_config.retention_period_days, 1)) == coalesce(bucket_config.retention_period_days, 1) &&
      coalesce(bucket_config.retention_period_days, 1) <= 24855 &&
      (!coalesce(bucket_config.retention_is_locked, false) || bucket_config.retention_period_days != null)
    ])
    error_message = "When specified, retention_period_days must be a whole integer between 1 and 24855 inclusive, and retention_is_locked cannot be true when retention_period_days is null."
  }

  # Validate Cloud KMS key resource ID format when customer-managed encryption (CMEK) is configured.
  validation {
    condition = alltrue([
      for bucket_key, bucket_config in var.storage_buckets :
      bucket_config.kms_key_name == null || can(regex("^projects/[^/]+/locations/[^/]+/keyRings/[^/]+/cryptoKeys/[^/]+$", trimspace(coalesce(bucket_config.kms_key_name, ""))))
    ])
    error_message = "When specified, kms_key_name must be a valid Cloud KMS cryptoKey resource ID (projects/<project>/locations/<location>/keyRings/<keyring>/cryptoKeys/<key>)."
  }

  # Validate lifecycle rule action types, required action-specific attributes (target storage_class
  # for SetStorageClass, age for AbortIncompleteMultipartUpload), and ensure at least one non-empty condition is set.
  validation {
    condition = alltrue(flatten([
      for bucket_key, bucket_config in var.storage_buckets : [
        for rule in coalesce(bucket_config.lifecycle_rules, []) :
        contains(["Delete", "SetStorageClass", "AbortIncompleteMultipartUpload"], rule.action.type) && (
          rule.action.type != "SetStorageClass" ||
          contains(["STANDARD", "NEARLINE", "COLDLINE", "ARCHIVE"], coalesce(rule.action.storage_class, "INVALID"))
          ) && (
          rule.action.type != "AbortIncompleteMultipartUpload" ||
          rule.condition.age != null
          ) && (
          rule.condition.age == null || (coalesce(rule.condition.age, 0) >= 0 && floor(coalesce(rule.condition.age, 0)) == coalesce(rule.condition.age, 0))
          ) && (
          rule.condition.num_newer_versions == null || (coalesce(rule.condition.num_newer_versions, 0) >= 0 && floor(coalesce(rule.condition.num_newer_versions, 0)) == coalesce(rule.condition.num_newer_versions, 0))
          ) && (
          rule.condition.days_since_noncurrent_time == null || (coalesce(rule.condition.days_since_noncurrent_time, 0) >= 0 && floor(coalesce(rule.condition.days_since_noncurrent_time, 0)) == coalesce(rule.condition.days_since_noncurrent_time, 0))
          ) && (
          rule.condition.with_state == null || contains(["LIVE", "ARCHIVED", "ANY"], coalesce(rule.condition.with_state, "INVALID"))
          ) && anytrue([
            rule.condition.age != null,
            rule.condition.created_before != null,
            rule.condition.with_state != null,
            length(coalesce(rule.condition.matches_storage_class, [])) > 0,
            length(coalesce(rule.condition.matches_prefix, [])) > 0,
            length(coalesce(rule.condition.matches_suffix, [])) > 0,
            rule.condition.num_newer_versions != null,
            rule.condition.days_since_noncurrent_time != null,
        ])
      ]
    ]))
    error_message = "Lifecycle rule action.type must be Delete, SetStorageClass, or AbortIncompleteMultipartUpload; SetStorageClass rules must specify a valid target storage_class; AbortIncompleteMultipartUpload rules must specify condition.age; numeric conditions must be non-negative whole integers; with_state must be LIVE, ARCHIVED, or ANY; and every rule must specify at least one non-empty condition attribute."
  }

  # Validate per-bucket label formatting and ensure merged module + bucket labels stay within GCP's 64-label limit.
  validation {
    condition = alltrue(flatten([
      for bucket_key, bucket_config in var.storage_buckets : concat(
        [length(merge(var.labels, coalesce(bucket_config.labels, {}))) <= 64],
        [
          for label_key, label_value in coalesce(bucket_config.labels, {}) :
          can(regex("^[a-z][a-z0-9_-]{0,62}$", label_key)) && can(regex("^[a-z0-9_-]{1,63}$", label_value))
        ]
      )
    ]))
    error_message = "Per-bucket labels must use valid non-empty GCP label keys and values (lowercase alphanumeric, hyphens, and underscores) and total merged labels per bucket must not exceed 64."
  }
}

# --- Central MLflow Server Integration & Model Artifact Storage Configuration ---

variable "mlflow_integrations" {
  type = map(object({
    central_sa_email               = string
    tracking_uri                   = string
    artifacts_bucket_key           = optional(string, "artifacts")
    artifacts_bucket_name          = optional(string, "")
    secret_id                      = optional(string, "mlflow-tracking-uri")
    ml_runner_sa_account_id        = optional(string, "ml-modeling-sa")
    cluster_accessor_sa_account_id = optional(string, "sa-shared-gke-accessor")
    labels                         = optional(map(string), {})
  }))
  description = "Map of Central MLflow integration configurations keyed by logical integration identifier (e.g., \"central\"). Configures cross-project model artifact bucket IAM for central_sa_email and ml_runner_sa_account_id, provisions the Secret Manager secret storing tracking_uri, and binds secretAccessor IAM for ml_runner_sa_account_id and cluster_accessor_sa_account_id (with automatic fallback from sa-shared-gke-accessor to sa-cluster-accessor). Defaults to an empty map."
  default     = {}
  nullable    = false

  # Validate integration map keys and ensure each entry resolves to a valid, unique Secret Manager secret_id.
  validation {
    condition = alltrue([
      for mlflow_key, mlflow_config in var.mlflow_integrations :
      can(regex("^[a-z0-9][a-z0-9_-]{0,61}[a-z0-9]?$", mlflow_key)) &&
      can(regex("^[a-zA-Z0-9_-]{1,255}$", mlflow_config.secret_id))
    ]) && length(var.mlflow_integrations) == length(distinct([for mlflow_key, mlflow_config in var.mlflow_integrations : mlflow_config.secret_id]))
    error_message = "Each mlflow_integrations key must be a valid lowercase identifier, and each secret_id must be a unique, valid Secret Manager secret ID (1-255 alphanumeric characters, hyphens, or underscores)."
  }

  # Validate central MLflow service account email format.
  validation {
    condition = alltrue([
      for mlflow_key, mlflow_config in var.mlflow_integrations :
      can(regex("^[a-z0-9][a-z0-9._-]*[a-z0-9]@[a-z0-9][a-z0-9.-]*\\.gserviceaccount\\.com$", trimspace(mlflow_config.central_sa_email))) &&
      !strcontains(trimspace(mlflow_config.central_sa_email), "..")
    ])
    error_message = "Each mlflow_integrations.central_sa_email must be a valid lowercase GCP service account email ending in .gserviceaccount.com."
  }

  # Validate central MLflow tracking URI format (HTTPS URL, valid hostname, optional TCP port 1-65535, no whitespace).
  validation {
    condition = alltrue([
      for mlflow_key, mlflow_config in var.mlflow_integrations :
      can(regex("^https://[a-zA-Z0-9]([a-zA-Z0-9-]*[a-zA-Z0-9])?(\\.[a-zA-Z0-9]([a-zA-Z0-9-]*[a-zA-Z0-9])?)*(:([1-9][0-9]{0,3}|[1-5][0-9]{4}|6[0-4][0-9]{3}|65[0-4][0-9]{2}|655[0-2][0-9]|6553[0-5]))?(/[^\\s]*)?$", trimspace(mlflow_config.tracking_uri)))
    ])
    error_message = "Each mlflow_integrations.tracking_uri must be a valid HTTPS URL (starting with https://, valid hostname, optional port 1-65535, and no whitespace)."
  }

  # Validate artifacts_bucket_key and optional artifacts_bucket_name against GCS bucket naming rules.
  validation {
    condition = alltrue([
      for mlflow_key, mlflow_config in var.mlflow_integrations : (
        can(regex("^[a-z0-9][a-z0-9._-]{1,61}[a-z0-9]$", mlflow_config.artifacts_bucket_key)) &&
        !strcontains(mlflow_config.artifacts_bucket_key, "..") &&
        !strcontains(mlflow_config.artifacts_bucket_key, "google") &&
        !strcontains(mlflow_config.artifacts_bucket_key, "g00gle")
        ) && (
        mlflow_config.artifacts_bucket_name == "" || (
          can(regex("^[a-z0-9][a-z0-9._-]{1,61}[a-z0-9]$", mlflow_config.artifacts_bucket_name)) &&
          !strcontains(mlflow_config.artifacts_bucket_name, "..") &&
          !startswith(mlflow_config.artifacts_bucket_name, "goog") &&
          !strcontains(mlflow_config.artifacts_bucket_name, "google") &&
          !strcontains(mlflow_config.artifacts_bucket_name, "g00gle")
        )
      )
    ])
    error_message = "Each mlflow_integrations.artifacts_bucket_key and artifacts_bucket_name (when specified) must be valid GCS bucket names (3-63 lowercase letters, numbers, hyphens, underscores, or dots; no gs:// prefix; not containing '..', 'google', or 'g00gle', or starting with 'goog')."
  }

  # Validate workload runner and cluster accessor service account IDs.
  validation {
    condition = alltrue([
      for mlflow_key, mlflow_config in var.mlflow_integrations :
      can(regex("^[a-z][a-z0-9-]{4,28}[a-z0-9]$", mlflow_config.ml_runner_sa_account_id)) &&
      can(regex("^[a-z][a-z0-9-]{4,28}[a-z0-9]$", mlflow_config.cluster_accessor_sa_account_id))
    ])
    error_message = "Each mlflow_integrations.ml_runner_sa_account_id and cluster_accessor_sa_account_id must be a valid GCP service account ID (6-30 lowercase alphanumeric characters and hyphens)."
  }

  # Validate per-integration label formatting and ensure merged module + integration labels stay within GCP's 64-label limit.
  validation {
    condition = alltrue(flatten([
      for mlflow_key, mlflow_config in var.mlflow_integrations : concat(
        [length(merge(var.labels, mlflow_config.labels)) <= 64],
        [
          for label_key, label_value in mlflow_config.labels :
          can(regex("^[a-z][a-z0-9_-]{0,62}$", label_key)) && can(regex("^[a-z0-9_-]{1,63}$", label_value))
        ]
      )
    ]))
    error_message = "Per-integration labels in mlflow_integrations must use valid non-empty GCP label keys and values (lowercase alphanumeric, hyphens, and underscores) and total merged labels per secret must not exceed 64."
  }
}

# --- Voxel 51 / FiftyOne Integration Configuration (Raw Images Bridge & MongoDB Secret) ---

variable "voxel_integration" {
  type = object({
    enabled                = optional(bool, false)
    sa_email               = optional(string, "")
    raw_images_bucket_key  = optional(string, "raw-images")
    raw_images_bucket_name = optional(string, "")
    mongodb_secret = optional(object({
      mongodb_uri                    = string
      secret_id                      = optional(string, "fiftyone-mongodb-uri")
      ml_runner_sa_account_id        = optional(string, "ml-modeling-sa")
      cluster_accessor_sa_account_id = optional(string, "sa-shared-gke-accessor")
      labels                         = optional(map(string), {})
    }), null)
  })
  description = <<-EOT
    Optional Voxel 51 (FiftyOne) integration configuration supporting two independently toggleable capabilities:
      1. Cross-project raw-images GCS bucket IAM bridge (enabled = true):
         - enabled:                Enable the Voxel 51 raw-images bucket IAM bridge (default false).
         - sa_email:               Service account email of the Voxel 51 application (required when enabled is true).
         - raw_images_bucket_key:  Logical key in var.storage_buckets identifying the tenant raw images bucket (default "raw-images").
         - raw_images_bucket_name: Optional explicit GCS bucket name override when not managed via var.storage_buckets[raw_images_bucket_key].
      2. FiftyOne MongoDB URI Secret Manager provisioning (mongodb_secret != null):
         - mongodb_uri:                    Valid mongodb:// or mongodb+srv:// connection URI (sensitive).
         - secret_id:                      Secret Manager secret ID (default "fiftyone-mongodb-uri").
         - ml_runner_sa_account_id:        Tenant ML runner SA granted secretAccessor (default "ml-modeling-sa").
         - cluster_accessor_sa_account_id: Shared GKE cluster accessor SA granted secretAccessor (default "sa-shared-gke-accessor", with fallback to "sa-cluster-accessor").
         - labels:                         Optional per-secret labels merged with var.labels.
  EOT
  default     = {}
  nullable    = false
  sensitive   = true

  validation {
    condition     = !var.voxel_integration.enabled || trimspace(var.voxel_integration.sa_email) != ""
    error_message = "When voxel_integration.enabled is true, voxel_integration.sa_email must be provided."
  }

  validation {
    condition = (
      trimspace(var.voxel_integration.sa_email) == "" || (
        can(regex("^[a-z0-9][a-z0-9._-]*[a-z0-9]@[a-z0-9][a-z0-9.-]*\\.gserviceaccount\\.com$", trimspace(var.voxel_integration.sa_email))) &&
        !strcontains(trimspace(var.voxel_integration.sa_email), "..")
      )
    )
    error_message = "When specified, voxel_integration.sa_email must be a valid lowercase GCP service account email ending in .gserviceaccount.com."
  }

  validation {
    condition = (
      can(regex("^[a-z0-9][a-z0-9._-]{1,61}[a-z0-9]$", trimspace(var.voxel_integration.raw_images_bucket_key))) &&
      !strcontains(trimspace(var.voxel_integration.raw_images_bucket_key), "..") &&
      !strcontains(trimspace(var.voxel_integration.raw_images_bucket_key), "google") &&
      !strcontains(trimspace(var.voxel_integration.raw_images_bucket_key), "g00gle")
    )
    error_message = "voxel_integration.raw_images_bucket_key must be a valid GCS bucket key (3-63 lowercase letters, numbers, hyphens, underscores, or dots; not containing '..', 'google', or 'g00gle')."
  }

  validation {
    condition = (
      trimspace(var.voxel_integration.raw_images_bucket_name) == "" || (
        can(regex("^[a-z0-9][a-z0-9._-]{1,61}[a-z0-9]$", trimspace(var.voxel_integration.raw_images_bucket_name))) &&
        !strcontains(trimspace(var.voxel_integration.raw_images_bucket_name), "..") &&
        !startswith(trimspace(var.voxel_integration.raw_images_bucket_name), "goog") &&
        !strcontains(trimspace(var.voxel_integration.raw_images_bucket_name), "google") &&
        !strcontains(trimspace(var.voxel_integration.raw_images_bucket_name), "g00gle")
      )
    )
    error_message = "When specified, voxel_integration.raw_images_bucket_name must be a valid GCS bucket name (3-63 lowercase letters, numbers, hyphens, underscores, or dots; no gs:// prefix; not containing '..', 'google', or 'g00gle', or starting with 'goog')."
  }

  validation {
    condition = (
      !var.voxel_integration.enabled ||
      trimspace(var.voxel_integration.raw_images_bucket_name) != "" ||
      contains(keys(var.storage_buckets), trimspace(var.voxel_integration.raw_images_bucket_key))
    )
    error_message = "When voxel_integration.enabled is true, voxel_integration.raw_images_bucket_key must exist in var.storage_buckets or voxel_integration.raw_images_bucket_name must be provided."
  }

  validation {
    condition     = var.voxel_integration.mongodb_secret == null ? true : (var.voxel_integration.mongodb_secret.mongodb_uri != null ? can(regex("^mongodb(\\+srv)?://[^\\s]+$", trimspace(var.voxel_integration.mongodb_secret.mongodb_uri))) : false)
    error_message = "voxel_integration.mongodb_secret.mongodb_uri must be a valid mongodb:// or mongodb+srv:// connection URI with no whitespace."
  }

  validation {
    condition     = var.voxel_integration.mongodb_secret == null ? true : can(regex("^[a-zA-Z0-9_-]{1,255}$", var.voxel_integration.mongodb_secret.secret_id))
    error_message = "voxel_integration.mongodb_secret.secret_id must be a valid Secret Manager secret ID (1-255 alphanumeric characters, hyphens, or underscores)."
  }

  validation {
    condition = var.voxel_integration.mongodb_secret == null ? true : !contains(
      [for m in values(var.mlflow_integrations) : m.secret_id],
      var.voxel_integration.mongodb_secret.secret_id
    )
    error_message = "voxel_integration.mongodb_secret.secret_id must not collide with any secret_id configured in mlflow_integrations."
  }

  validation {
    condition = var.voxel_integration.mongodb_secret == null ? true : (
      can(regex("^[a-z][a-z0-9-]{4,28}[a-z0-9]$", var.voxel_integration.mongodb_secret.ml_runner_sa_account_id)) &&
      can(regex("^[a-z][a-z0-9-]{4,28}[a-z0-9]$", var.voxel_integration.mongodb_secret.cluster_accessor_sa_account_id))
    )
    error_message = "voxel_integration.mongodb_secret.ml_runner_sa_account_id and cluster_accessor_sa_account_id must be valid GCP service account IDs (6-30 lowercase alphanumeric characters and hyphens)."
  }

  validation {
    condition = var.voxel_integration.mongodb_secret == null ? true : (
      length(merge(var.labels, var.voxel_integration.mongodb_secret.labels)) <= 64 && alltrue([
        for label_key, label_value in var.voxel_integration.mongodb_secret.labels :
        can(regex("^[a-z][a-z0-9_-]{0,62}$", label_key)) && can(regex("^[a-z0-9_-]{1,63}$", label_value))
      ])
    )
    error_message = "Labels in voxel_integration.mongodb_secret must use valid non-empty GCP label keys and values and total merged labels must not exceed 64."
  }
}
