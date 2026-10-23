###############################################
#  AGCO GCS bucket
#
#  A thin wrapper around Google's cloud-storage simple_bucket module. The bucket resource comes
#  from Google; the interface, the fixed baseline and the IAM bindings are this module's own.
#
#  Fixed and not configurable: uniform bucket-level access, public access prevention enforced,
#  and no IAM through the Google module. Its iam_members are keyed by list index, so adding a
#  grant at the front recreates every binding after it. Bindings are created here instead,
#  keyed by role and member.
###############################################

# Trivy GCP-0066 (customer-managed key) and GCP-0078 (versioning) are accepted. Buckets use
# Google-managed encryption, and versioning is the caller's choice (versioning_enabled): log and
# metric stores delete their own objects, where versioning only keeps deleted data billed.
# trivy:ignore:AVD-GCP-0066 trivy:ignore:AVD-GCP-0078
module "bucket" {
  source  = "terraform-google-modules/cloud-storage/google//modules/simple_bucket"
  version = "12.4.1"

  project_id    = var.project_id
  name          = var.name
  location      = var.location
  storage_class = var.storage_class
  labels        = var.labels
  force_destroy = var.force_destroy

  bucket_policy_only       = true
  public_access_prevention = "enforced"
  iam_members              = []

  versioning      = var.versioning_enabled
  lifecycle_rules = var.lifecycle_rules

  # Days here, seconds in the Google module.
  soft_delete_policy = { retention_duration_seconds = var.soft_delete_retention_days * 86400 }

  retention_policy = var.retention_policy == null ? null : {
    is_locked        = var.retention_policy.is_locked
    retention_period = var.retention_policy.retention_period_days * 86400
  }
}

data "google_project" "workload_identity" {
  for_each   = toset([for access in var.workload_identity_access : coalesce(access.cluster_project_id, var.project_id)])
  project_id = each.value
}

resource "google_storage_bucket_iam_member" "members" {
  for_each = local.iam_members

  bucket = module.bucket.name
  role   = each.value.role
  member = each.value.member
}
