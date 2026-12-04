# Log storage for Loki on a GKE cluster with Workload Identity.
#
# Two buckets: chunks with an age rule, and ruler storage without one, so alerting rules are never
# removed by the chunks lifecycle. Loki's Kubernetes service account monitoring/loki gets
# objectAdmin on both through Workload Identity Federation for GKE.

terraform {
  required_version = ">= 1.9.0"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = ">= 6.37, < 9"
    }
  }
}

variable "project_id" {
  description = "Project of the buckets and of the GKE cluster."
  type        = string
}

variable "name_prefix" {
  description = "Prefix of the bucket names."
  type        = string
}

locals {
  labels = { managed-by = "terraform", owner = "ai-platform" }

  loki_access = [
    { namespace = "monitoring", service_account = "loki", role = "roles/storage.objectAdmin" },
  ]
}

module "loki_chunks" {
  source = "../../../../../modules/cloud/gcp/gcs-bucket"

  project_id = var.project_id
  name       = "${var.name_prefix}-loki-chunks"
  labels     = local.labels

  lifecycle_rules = [
    { action = { type = "Delete" }, condition = { age = 97 } },
    { action = { type = "AbortIncompleteMultipartUpload" }, condition = { age = 7 } },
  ]

  workload_identity_access = local.loki_access
}

module "loki_ruler" {
  source = "../../../../../modules/cloud/gcp/gcs-bucket"

  project_id = var.project_id
  name       = "${var.name_prefix}-loki-ruler"
  labels     = local.labels

  workload_identity_access = local.loki_access
}

output "buckets" {
  value = [module.loki_chunks.url, module.loki_ruler.url]
}
