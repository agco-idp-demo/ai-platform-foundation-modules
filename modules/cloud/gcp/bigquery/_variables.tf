variable "project_id" {
  description = "Project the dataset is created in."
  type        = string
}

variable "dataset_id" {
  description = "Dataset ID. Letters, digits and underscores. ForceNew: changing it destroys and recreates the dataset."
  type        = string

  validation {
    condition     = can(regex("^[A-Za-z0-9_]+$", var.dataset_id)) && length(var.dataset_id) <= 1024
    error_message = "dataset_id must be 1-1024 characters of letters, digits and underscores."
  }
}

variable "friendly_name" {
  description = "Display name of the dataset."
  type        = string
  default     = null
}

variable "description" {
  description = "Dataset description."
  type        = string
  default     = null
}

variable "location" {
  description = "Dataset location: a region (default europe-west3, matching the clusters) or a multi-region (EU, US). ForceNew."
  type        = string
  default     = "europe-west3"
}

variable "labels" {
  description = "Dataset labels. Also added to every table and view, where a table's own labels win."
  type        = map(string)

  validation {
    condition     = length(var.labels) > 0
    error_message = "labels must not be empty."
  }
}

variable "resource_tags" {
  description = "Resource Manager tags on the dataset, as tag key namespaced name => tag value short name."
  type        = map(string)
  default     = {}
}

variable "deletion_protection" {
  description = "Block Terraform from deleting tables and external tables. A table's own deletion_protection wins."
  type        = bool
  default     = true
}

variable "delete_contents_on_destroy" {
  description = "Delete all tables when the dataset is destroyed. When false, destroying a dataset that still holds tables fails."
  type        = bool
  default     = false
}

variable "default_table_expiration_ms" {
  description = "Default lifetime of new tables, in milliseconds. Null: tables never expire. Minimum 3600000 (one hour)."
  type        = number
  default     = null

  validation {
    condition     = var.default_table_expiration_ms == null ? true : var.default_table_expiration_ms >= 3600000
    error_message = "default_table_expiration_ms must be at least 3600000 (one hour)."
  }
}

variable "default_partition_expiration_ms" {
  description = "Default lifetime of partitions in new partitioned tables, in milliseconds. Null: partitions never expire."
  type        = number
  default     = null
}

variable "max_time_travel_hours" {
  description = "Time travel window in hours: a multiple of 24 between 48 and 168. Null keeps the BigQuery default (168)."
  type        = number
  default     = null

  validation {
    condition     = var.max_time_travel_hours == null ? true : (var.max_time_travel_hours >= 48 && var.max_time_travel_hours <= 168 && var.max_time_travel_hours % 24 == 0)
    error_message = "max_time_travel_hours must be a multiple of 24 between 48 and 168."
  }
}

variable "storage_billing_model" {
  description = "Storage billing model: LOGICAL or PHYSICAL. Null keeps the BigQuery default (LOGICAL)."
  type        = string
  default     = null

  validation {
    condition     = var.storage_billing_model == null ? true : contains(["LOGICAL", "PHYSICAL"], var.storage_billing_model)
    error_message = "storage_billing_model must be LOGICAL or PHYSICAL."
  }
}

variable "encryption_key" {
  description = "Cloud KMS key for tables in the dataset (CMEK). Null: Google-managed encryption."
  type        = string
  default     = null
}

variable "access" {
  description = <<-EOT
    Dataset access entries. Authoritative: the dataset gets exactly these entries. Each entry
    sets a role (roles/bigquery.dataOwner, dataEditor or dataViewer, or OWNER, WRITER, READER)
    and exactly one of domain, group_by_email, user_by_email or special_group
    (projectOwners, projectWriters, projectReaders). Public groups are not allowed.
  EOT
  type = list(object({
    role           = string
    domain         = optional(string)
    group_by_email = optional(string)
    user_by_email  = optional(string)
    special_group  = optional(string)
  }))
  default = [
    { role = "roles/bigquery.dataOwner", special_group = "projectOwners" },
  ]

  validation {
    condition = alltrue([
      for entry in var.access :
      length([for value in [entry.domain, entry.group_by_email, entry.user_by_email, entry.special_group] : value if value != null]) == 1
    ])
    error_message = "Each access entry must set exactly one of domain, group_by_email, user_by_email or special_group."
  }

  validation {
    condition     = alltrue([for entry in var.access : !contains(["allUsers", "allAuthenticatedUsers"], coalesce(entry.special_group, "-"))])
    error_message = "Public access (allUsers, allAuthenticatedUsers) is not allowed."
  }

  validation {
    condition = alltrue([
      for entry in var.access :
      contains(["roles/bigquery.dataOwner", "roles/bigquery.dataEditor", "roles/bigquery.dataViewer", "OWNER", "WRITER", "READER"], entry.role)
    ])
    error_message = "access role must be roles/bigquery.dataOwner, dataEditor or dataViewer, or OWNER, WRITER or READER."
  }
}

variable "tables" {
  description = "Tables. schema is a JSON string (jsonencode of the column list)."
  type = list(object({
    table_id                 = string
    description              = optional(string)
    table_name               = optional(string)
    schema                   = string
    clustering               = optional(list(string), [])
    require_partition_filter = optional(bool)
    time_partitioning = optional(object({
      expiration_ms = string
      field         = string
      type          = string
    }))
    range_partitioning = optional(object({
      field = string
      range = object({
        start    = string
        end      = string
        interval = string
      })
    }))
    expiration_time     = optional(string)
    deletion_protection = optional(bool)
    labels              = optional(map(string), {})
  }))
  default = []

  validation {
    condition     = length(var.tables) == length(distinct([for table in var.tables : table.table_id]))
    error_message = "table_id values must be unique."
  }
}

variable "views" {
  description = "Logical views."
  type = list(object({
    view_id        = string
    description    = optional(string)
    query          = string
    use_legacy_sql = optional(bool, false)
    labels         = optional(map(string), {})
  }))
  default = []

  validation {
    condition     = length(var.views) == length(distinct([for view in var.views : view.view_id]))
    error_message = "view_id values must be unique."
  }
}

variable "materialized_views" {
  description = "Materialized views."
  type = list(object({
    view_id             = string
    description         = optional(string)
    query               = string
    enable_refresh      = optional(bool, true)
    refresh_interval_ms = optional(string, "1800000")
    clustering          = optional(list(string), [])
    time_partitioning = optional(object({
      expiration_ms            = string
      field                    = string
      type                     = string
      require_partition_filter = bool
    }))
    range_partitioning = optional(object({
      field = string
      range = object({
        start    = string
        end      = string
        interval = string
      })
    }))
    expiration_time = optional(string)
    max_staleness   = optional(string)
    labels          = optional(map(string), {})
  }))
  default = []
}

variable "external_tables" {
  description = "External tables (Cloud Storage, Google Sheets). Every block must be set; use null for the ones that do not apply."
  type = list(object({
    table_id              = string
    description           = optional(string)
    autodetect            = bool
    compression           = string
    ignore_unknown_values = bool
    max_bad_records       = number
    schema                = string
    source_format         = string
    source_uris           = list(string)
    csv_options = object({
      quote                 = string
      allow_jagged_rows     = bool
      allow_quoted_newlines = bool
      encoding              = string
      field_delimiter       = string
      skip_leading_rows     = number
    })
    google_sheets_options = object({
      range             = string
      skip_leading_rows = number
    })
    hive_partitioning_options = object({
      mode              = string
      source_uri_prefix = string
    })
    expiration_time     = optional(string)
    max_staleness       = optional(string)
    deletion_protection = optional(bool)
    labels              = optional(map(string), {})
  }))
  default = []
}

variable "routines" {
  description = "Routines (SQL or JavaScript functions, procedures)."
  type = list(object({
    routine_id      = string
    routine_type    = string
    language        = string
    definition_body = string
    return_type     = string
    description     = string
    arguments = optional(list(object({
      name          = string
      data_type     = string
      argument_kind = string
      mode          = string
    })), [])
  }))
  default = []
}
