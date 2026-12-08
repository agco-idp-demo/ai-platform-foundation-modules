# A reporting dataset with one partitioned table and a view over it.
#
# Data access is dataset-level: project owners keep ownership and an analysts group reads.
# Loading rows is the application's job, not Terraform's.

terraform {
  required_version = ">= 1.9.0"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = ">= 5.39, < 8"
    }
  }
}

variable "project_id" {
  description = "Project of the dataset."
  type        = string
}

variable "readers_group" {
  description = "Google group that reads the dataset."
  type        = string
}

module "reporting" {
  source = "../../../../../modules/cloud/gcp/bigquery"

  project_id  = var.project_id
  dataset_id  = "reporting"
  description = "Daily orders and the views on them."
  labels      = { managed-by = "terraform", owner = "ai-platform" }

  access = [
    { role = "roles/bigquery.dataOwner", special_group = "projectOwners" },
    { role = "roles/bigquery.dataViewer", group_by_email = var.readers_group },
  ]

  tables = [
    {
      table_id = "orders"
      schema = jsonencode([
        { name = "order_id", type = "STRING", mode = "REQUIRED" },
        { name = "country", type = "STRING", mode = "REQUIRED" },
        { name = "amount_eur", type = "NUMERIC", mode = "NULLABLE" },
        { name = "ordered_at", type = "TIMESTAMP", mode = "REQUIRED" },
      ])
      clustering = ["country"]
      time_partitioning = {
        type          = "DAY"
        field         = "ordered_at"
        expiration_ms = null
      }
    },
  ]

  views = [
    {
      view_id = "orders_last_7_days"
      query   = "SELECT * FROM `${var.project_id}.reporting.orders` WHERE ordered_at >= TIMESTAMP_SUB(CURRENT_TIMESTAMP(), INTERVAL 7 DAY)"
    },
  ]
}

output "table_ids" {
  value = module.reporting.table_ids
}
