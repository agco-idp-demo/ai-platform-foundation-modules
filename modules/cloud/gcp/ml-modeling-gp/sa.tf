# Copyright 2026 Google. This software is provided as-is, without warranty or
# representation for any use or purpose. Your use of it is subject to your
# agreement with Google.

# 1. Parameterized Service Accounts (skip creation when create_service_account = false, e.g. Path 1a pre-created ml-modeling-sa)
resource "google_service_account" "sas" {
  for_each = local._managed_service_accounts_map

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
  member  = local._sa_members[each.value.account_id]

  depends_on = [
    google_service_account.sas,
  ]
}

# 3. Dedicated Workload Identity Bindings for Tenant Service Accounts
resource "google_service_account_iam_member" "workload_identity_bindings" {
  for_each = local._gke_hub_enabled ? local._service_accounts_map : {}

  service_account_id = local._sa_names[each.key]
  role               = "roles/iam.workloadIdentityUser"
  member             = local._workload_identity_members[each.key]

  depends_on = [
    google_service_account.sas,
  ]
}

# 4. Self actAs (roles/iam.serviceAccountUser on itself) for Vertex AI pipeline submission
resource "google_service_account_iam_member" "self_act_as" {
  for_each = local._sa_self_act_as_map

  service_account_id = local._sa_names[each.key]
  role               = "roles/iam.serviceAccountUser"
  member             = local._sa_members[each.key]

  depends_on = [
    google_service_account.sas,
  ]
}

# 5. Keyless GitHub Actions OIDC Workload Identity Federation bindings (e.g. Path 2b <org>/<slug>-app -> ml-modeling-sa)
# Scoped to GitHub Environment subjects when github_wif_allowed_environments is non-empty; falls back to repository-wide principalSet otherwise.
resource "google_service_account_iam_member" "github_wif_bindings" {
  for_each = local._sa_github_wif_bindings

  service_account_id = local._sa_names[each.value.account_id]
  role               = "roles/iam.workloadIdentityUser"
  member             = each.value.member

  depends_on = [
    google_service_account.sas,
  ]
}

# 6. Scoped Service Account TokenCreator bindings for local developer impersonation
resource "google_service_account_iam_member" "impersonator_bindings" {
  for_each = local._sa_impersonator_bindings

  service_account_id = local._sa_names[each.value.account_id]
  role               = "roles/iam.serviceAccountTokenCreator"
  member             = each.value.member

  depends_on = [
    google_service_account.sas,
  ]
}
