# Copyright 2026 Google. This software is provided as-is, without warranty or
# representation for any use or purpose. Your use of it is subject to your
# agreement with Google.

# Grant the central MLflow tracking server service account objectAdmin access on the tenant
# model artifacts bucket so it can read and write model weights and artifacts across projects.
resource "google_storage_bucket_iam_member" "central_mlflow_admin" {
  for_each = local._resolved_mlflow_configs

  bucket = coalesce(each.value.resolved_artifacts_bucket_name, "missing-artifacts-bucket")
  role   = "roles/storage.objectAdmin"
  member = "serviceAccount:${each.value.central_sa_email}"

  depends_on = [
    google_storage_bucket.buckets,
  ]

  lifecycle {
    precondition {
      condition     = each.value.has_artifacts_bucket
      error_message = "For mlflow_integrations[\"${each.key}\"], the model artifacts bucket (${each.value.artifacts_bucket_key}) must exist in var.storage_buckets or be overridden via artifacts_bucket_name."
    }
  }
}

# Grant the tenant ML workload runner service account objectAdmin access on the model artifacts
# bucket so training and evaluation jobs can upload and retrieve model artifacts directly.
resource "google_storage_bucket_iam_member" "ml_runner_artifacts_admin" {
  for_each = local._resolved_mlflow_configs

  bucket = coalesce(each.value.resolved_artifacts_bucket_name, "missing-artifacts-bucket")
  role   = "roles/storage.objectAdmin"
  # Use a fallback principal string when the SA is absent from var.service_accounts so Terraform
  # surfaces the lifecycle precondition error cleanly instead of failing with a map index error.
  member = (
    each.value.has_ml_runner_sa
    ? local._sa_members[each.value.ml_runner_sa_id]
    : "serviceAccount:${each.value.ml_runner_sa_id}@${var.project_id}.iam.gserviceaccount.com"
  )

  depends_on = [
    google_storage_bucket.buckets,
    google_service_account.sas,
  ]

  lifecycle {
    precondition {
      condition     = each.value.has_artifacts_bucket
      error_message = "For mlflow_integrations[\"${each.key}\"], the model artifacts bucket (${each.value.artifacts_bucket_key}) must exist in var.storage_buckets or be overridden via artifacts_bucket_name."
    }
    precondition {
      condition     = each.value.has_ml_runner_sa
      error_message = "For mlflow_integrations[\"${each.key}\"], ml_runner_sa_account_id (${each.value.ml_runner_sa_id}) must exist in var.service_accounts."
    }
  }
}
