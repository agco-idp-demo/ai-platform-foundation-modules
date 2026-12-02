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
