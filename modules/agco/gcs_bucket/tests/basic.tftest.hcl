# Contract tests for the gcs_bucket module.
#
# mock_provider is required: the Validate workflow has no GCP credentials, so a real provider
# would fail to configure.

mock_provider "google" {
  override_data {
    target = data.google_project.workload_identity
    values = { number = "123456789012" }
  }
}

variables {
  project_id = "test-project"
  name       = "test-loki-chunks"
  labels     = { environment = "test" }
}

run "baseline_is_fixed" {
  command = plan

  assert {
    condition     = module.bucket.bucket.uniform_bucket_level_access == true
    error_message = "Uniform bucket-level access must always be on."
  }

  assert {
    condition     = module.bucket.bucket.public_access_prevention == "enforced"
    error_message = "Public access prevention must always be enforced."
  }

  assert {
    condition     = upper(module.bucket.bucket.location) == "EUROPE-WEST3"
    error_message = "The default location must be europe-west3."
  }

  assert {
    condition     = module.bucket.bucket.versioning[0].enabled == false
    error_message = "Versioning must be off by default."
  }

  assert {
    condition     = module.bucket.bucket.force_destroy == false
    error_message = "force_destroy must be off by default."
  }

  assert {
    condition     = length(google_storage_bucket_iam_member.members) == 0
    error_message = "No IAM bindings without iam_members or workload_identity_access."
  }
}

run "soft_delete_days_become_seconds" {
  command = plan

  variables {
    soft_delete_retention_days = 7
  }

  assert {
    condition     = module.bucket.bucket.soft_delete_policy[0].retention_duration_seconds == 604800
    error_message = "soft_delete_retention_days must be passed to the Google module in seconds."
  }
}

run "soft_delete_off_by_default" {
  command = plan

  assert {
    condition     = module.bucket.bucket.soft_delete_policy[0].retention_duration_seconds == 0
    error_message = "Soft delete must be off by default."
  }
}

run "retention_days_become_seconds" {
  command = plan

  variables {
    retention_policy = { retention_period_days = 30 }
  }

  assert {
    condition     = tonumber(module.bucket.bucket.retention_policy[0].retention_period) == 2592000
    error_message = "retention_period_days must be passed to the Google module in seconds."
  }

  assert {
    condition     = module.bucket.bucket.retention_policy[0].is_locked == false
    error_message = "A retention policy must not be locked unless asked."
  }
}

run "lifecycle_rules_are_passed_through" {
  command = plan

  variables {
    lifecycle_rules = [
      { action = { type = "Delete" }, condition = { age = 97 } },
      { action = { type = "AbortIncompleteMultipartUpload" }, condition = { age = 7 } },
    ]
  }

  assert {
    condition     = length(module.bucket.bucket.lifecycle_rule) == 2
    error_message = "Every lifecycle rule must reach the bucket."
  }

  assert {
    condition     = anytrue([for rule in module.bucket.bucket.lifecycle_rule : anytrue([for rule_condition in rule.condition : rule_condition.age == 97])])
    error_message = "Lifecycle conditions must be passed as given."
  }
}

run "workload_identity_principal" {
  command = plan

  variables {
    workload_identity_access = [
      { namespace = "monitoring", service_account = "loki", role = "roles/storage.objectAdmin" },
    ]
  }

  assert {
    condition     = google_storage_bucket_iam_member.members["roles/storage.objectAdmin test-project/monitoring/loki"].member == "principal://iam.googleapis.com/projects/123456789012/locations/global/workloadIdentityPools/test-project.svc.id.goog/subject/ns/monitoring/sa/loki"
    error_message = "The Kubernetes service account must be granted as a Workload Identity Federation principal of the bucket's project."
  }
}

run "workload_identity_in_another_project" {
  command = plan

  variables {
    workload_identity_access = [
      { namespace = "monitoring", service_account = "loki", role = "roles/storage.objectViewer", cluster_project_id = "cluster-project" },
    ]
  }

  assert {
    condition     = strcontains(google_storage_bucket_iam_member.members["roles/storage.objectViewer cluster-project/monitoring/loki"].member, "workloadIdentityPools/cluster-project.svc.id.goog/")
    error_message = "cluster_project_id must select the cluster's Workload Identity pool."
  }
}

run "iam_bindings_are_keyed_by_role_and_member" {
  command = plan

  variables {
    iam_members = [
      { role = "roles/storage.objectViewer", member = "group:readers@example.com" },
      { role = "roles/storage.objectAdmin", member = "serviceAccount:writer@test-project.iam.gserviceaccount.com" },
    ]
  }

  assert {
    condition = toset(keys(google_storage_bucket_iam_member.members)) == toset([
      "roles/storage.objectViewer group:readers@example.com",
      "roles/storage.objectAdmin serviceAccount:writer@test-project.iam.gserviceaccount.com",
    ])
    error_message = "Bindings must be keyed by role and member, not by list position."
  }
}

run "public_member_is_rejected" {
  command = plan

  variables {
    iam_members = [{ role = "roles/storage.objectViewer", member = "allUsers" }]
  }

  expect_failures = [var.iam_members]
}

run "invalid_name_is_rejected" {
  command = plan

  variables {
    name = "Test_Bucket"
  }

  expect_failures = [var.name]
}

run "empty_labels_are_rejected" {
  command = plan

  variables {
    labels = {}
  }

  expect_failures = [var.labels]
}

run "soft_delete_below_seven_days_is_rejected" {
  command = plan

  variables {
    soft_delete_retention_days = 3
  }

  expect_failures = [var.soft_delete_retention_days]
}

run "unknown_storage_class_is_rejected" {
  command = plan

  variables {
    storage_class = "REGIONAL"
  }

  expect_failures = [var.storage_class]
}

run "set_storage_class_without_class_is_rejected" {
  command = plan

  variables {
    lifecycle_rules = [{ action = { type = "SetStorageClass" }, condition = { age = 30 } }]
  }

  expect_failures = [var.lifecycle_rules]
}

run "unknown_lifecycle_action_is_rejected" {
  command = plan

  variables {
    lifecycle_rules = [{ action = { type = "Archive" }, condition = { age = 30 } }]
  }

  expect_failures = [var.lifecycle_rules]
}
