# Copyright 2026 Google. This software is provided as-is, without warranty or
# representation for any use or purpose. Your use of it is subject to your
# agreement with Google.

# 1. Parameterized Service Accounts (via list-of-objects)
resource "google_service_account" "sas" {
  for_each = local._service_accounts_map

  project      = var.project_id
  account_id   = each.value.account_id
  display_name = each.value.display_name != "" ? each.value.display_name : null
  description  = each.value.description != "" ? each.value.description : null
}

# 2. Parameterized Project IAM Permissions for Service Accounts
resource "google_project_iam_member" "sa_roles" {
  for_each = local._sa_permissions_map

  project = var.project_id
  role    = each.value.role
  member  = google_service_account.sas[each.value.account_id].member

  depends_on = [
    google_service_account.sas,
  ]
}

# 3. Dedicated Workload Identity Bindings for Tenant Service Accounts
resource "google_service_account_iam_member" "workload_identity_bindings" {
  for_each = local._gke_hub_enabled ? local._service_accounts_map : {}

  service_account_id = google_service_account.sas[each.key].name
  role               = "roles/iam.workloadIdentityUser"
  member             = local._workload_identity_members[each.key]
}
