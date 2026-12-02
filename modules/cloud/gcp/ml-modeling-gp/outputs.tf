# Copyright 2026 Google. This software is provided as-is, without warranty or
# representation for any use or purpose. Your use of it is subject to your
# agreement with Google.

output "project_id" {
  description = "Target GCP project ID."
  value       = var.project_id
}

output "service_accounts" {
  description = "Map of created service accounts, keyed by account_id."
  value = {
    for sa_key, sa_resource in google_service_account.sas : sa_key => {
      email                    = sa_resource.email
      member                   = sa_resource.member
      id                       = sa_resource.id
      unique_id                = sa_resource.unique_id
      display_name             = sa_resource.display_name
      ksa_name                 = local._service_accounts_map[sa_key].ksa_name
      workload_identity_member = local._workload_identity_members[sa_key]
    }
  }
}

output "tenant_namespace" {
  description = "Resolved Kubernetes namespace used for Workload Identity bindings."
  value       = local._resolved_tenant_namespace
}

output "workload_identity_members" {
  description = "Map of Workload Identity member principal strings, keyed by account_id."
  value       = local._workload_identity_members
}

# --- Cloud Storage Bucket Outputs ---

output "buckets" {
  description = "Map of provisioned google_storage_bucket resources keyed by logical bucket key."
  value       = google_storage_bucket.buckets
}

output "bucket_names" {
  description = "Map of logical bucket keys to provisioned GCS bucket names."
  value       = { for bucket_key, bucket in google_storage_bucket.buckets : bucket_key => bucket.name }
}

output "bucket_urls" {
  description = "Map of logical bucket keys to GCS bucket URLs (gs://<bucket_name>)."
  value       = { for bucket_key, bucket in google_storage_bucket.buckets : bucket_key => "gs://${bucket.name}" }
}

output "bucket_self_links" {
  description = "Map of logical bucket keys to GCS bucket self-links."
  value       = { for bucket_key, bucket in google_storage_bucket.buckets : bucket_key => "https://www.googleapis.com/storage/v1/b/${bucket.name}" }
}

# --- Central MLflow Server Integration & Model Artifact Storage Outputs ---

output "mlflow_artifact_roots" {
  description = "Map of logical MLflow integration keys to GCS artifact root URIs (gs://<bucket>/)."
  value = {
    for mlflow_key, mlflow_config in local._resolved_mlflow_configs :
    mlflow_key => mlflow_config.has_artifacts_bucket ? "gs://${mlflow_config.resolved_artifacts_bucket_name}/" : null
  }
}

output "mlflow_secret_ids" {
  description = "Map of logical MLflow integration keys to Secret Manager secret resource IDs (projects/<project>/secrets/<secret_id>)."
  value = {
    for mlflow_key, mlflow_secret in google_secret_manager_secret.mlflow_uri :
    mlflow_key => "projects/${mlflow_secret.project}/secrets/${mlflow_secret.secret_id}"
  }
}

output "mlflow_artifact_root" {
  description = "The primary GCS artifact root URI (gs://<bucket>/) for MLflow model artifacts when an MLflow integration is configured and the artifacts bucket is available, else null."
  value       = local._primary_mlflow_key != null ? (local._resolved_mlflow_configs[local._primary_mlflow_key].has_artifacts_bucket ? "gs://${local._resolved_mlflow_configs[local._primary_mlflow_key].resolved_artifacts_bucket_name}/" : null) : null
}

output "mlflow_secret_id" {
  description = "Resource ID of the primary MLflow tracking URI secret in Secret Manager (projects/<project>/secrets/<secret_id>) when provisioned, else null."
  value       = local._primary_mlflow_key != null ? "projects/${google_secret_manager_secret.mlflow_uri[local._primary_mlflow_key].project}/secrets/${google_secret_manager_secret.mlflow_uri[local._primary_mlflow_key].secret_id}" : null
}

# --- Voxel 51 Cross-Project Raw Images Data Bridge Outputs ---

output "voxel_bridge_configured" {
  description = "True when the cross-project raw images bucket IAM binding for Voxel 51 is active, false otherwise."
  value       = local._voxel_bridge_enabled
}
