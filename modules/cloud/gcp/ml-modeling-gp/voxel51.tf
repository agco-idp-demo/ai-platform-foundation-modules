# Copyright 2026 Google. This software is provided as-is, without warranty or
# representation for any use or purpose. Your use of it is subject to your
# agreement with Google.

# Grant the Voxel 51 service account read-only object access on the tenant's raw images GCS bucket.
resource "google_storage_bucket_iam_member" "voxel_raw_images_viewer" {
  count = local._voxel_bridge_enabled ? 1 : 0

  bucket = local._resolved_raw_images_bucket_name
  role   = "roles/storage.objectViewer"
  member = "serviceAccount:${local._trimmed_voxel_sa_email}"

  depends_on = [
    google_storage_bucket.buckets,
  ]
}

# Provision the Secret Manager secret container storing the FiftyOne (Voxel51)
# MongoDB connection URI when voxel_integration.mongodb_secret is configured.
resource "google_secret_manager_secret" "fiftyone_mongodb_uri" {
  count = local._fiftyone_resolved != null ? 1 : 0

  project   = var.project_id
  secret_id = local._fiftyone_resolved.secret_id
  labels    = local._fiftyone_resolved.labels

  replication {
    auto {}
  }
}

# Store the FiftyOne MongoDB connection URI as the active secret version.
resource "google_secret_manager_secret_version" "fiftyone_mongodb_uri_version" {
  count = local._fiftyone_resolved != null ? 1 : 0

  secret      = google_secret_manager_secret.fiftyone_mongodb_uri[0].id
  secret_data = trimspace(var.voxel_integration.mongodb_secret.mongodb_uri)

  lifecycle {
    create_before_destroy = true
  }
}

# Grant the tenant ML runner SA secretAccessor permissions to read the FiftyOne MongoDB URI secret.
resource "google_secret_manager_secret_iam_member" "fiftyone_ml_runner_accessor" {
  count = local._fiftyone_resolved != null ? 1 : 0

  project   = google_secret_manager_secret.fiftyone_mongodb_uri[0].project
  secret_id = google_secret_manager_secret.fiftyone_mongodb_uri[0].secret_id
  role      = "roles/secretmanager.secretAccessor"
  member = (
    local._fiftyone_resolved.has_ml_runner_sa
    ? local._sa_members[local._fiftyone_resolved.ml_runner_sa_id]
    : "serviceAccount:${local._fiftyone_resolved.ml_runner_sa_id}@${var.project_id}.iam.gserviceaccount.com"
  )

  depends_on = [
    google_service_account.sas,
  ]

  lifecycle {
    precondition {
      condition     = local._fiftyone_resolved.has_ml_runner_sa
      error_message = "For voxel_integration.mongodb_secret, ml_runner_sa_account_id (${local._fiftyone_resolved.ml_runner_sa_id}) must exist in var.service_accounts."
    }
  }
}

# Grant the shared GKE cluster accessor SA secretAccessor permissions so ESO / GKE workloads
# can synchronize the FiftyOne MongoDB URI secret. Skipped when it resolves to the same SA
# as ml_runner_sa_account_id to avoid duplicate IAM member bindings in Terraform state.
resource "google_secret_manager_secret_iam_member" "fiftyone_cluster_accessor" {
  count = local._fiftyone_resolved != null ? (local._fiftyone_resolved.resolved_cluster_accessor_sa_id != local._fiftyone_resolved.ml_runner_sa_id ? 1 : 0) : 0

  project   = google_secret_manager_secret.fiftyone_mongodb_uri[0].project
  secret_id = google_secret_manager_secret.fiftyone_mongodb_uri[0].secret_id
  role      = "roles/secretmanager.secretAccessor"
  member = (
    contains(keys(local._service_accounts_map), local._fiftyone_resolved.resolved_cluster_accessor_sa_id)
    ? local._sa_members[local._fiftyone_resolved.resolved_cluster_accessor_sa_id]
    : "serviceAccount:${local._fiftyone_resolved.resolved_cluster_accessor_sa_id}@${var.project_id}.iam.gserviceaccount.com"
  )

  depends_on = [
    google_service_account.sas,
  ]

  lifecycle {
    precondition {
      condition     = contains(keys(local._service_accounts_map), local._fiftyone_resolved.resolved_cluster_accessor_sa_id)
      error_message = "For voxel_integration.mongodb_secret, cluster_accessor_sa_account_id (${local._fiftyone_resolved.resolved_cluster_accessor_sa_id}) must exist in var.service_accounts."
    }
  }
}
