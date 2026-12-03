# Copyright 2026 Google. This software is provided as-is, without warranty or
# representation for any use or purpose. Your use of it is subject to your
# agreement with Google.

# These are plan-only unit tests with no prior state, so the Google provider never
# calls the API. Supplying a mock access token satisfies provider configuration
# without requiring Application Default Credentials (e.g. in CI).
provider "google" {
  access_token = "mock-access-token"
}

variables {
  project_id         = "prj-ml-vision-test-dev"
  gke_hub_project_id = "prj-ai-platform-hub"
  default_location   = "US"

  labels = {
    cost_center   = "ai-platform"
    business_unit = "ml-platform"
    owner         = "platform-engineering"
    environment   = "dev"
    project_id    = "prj-ml-vision-test-dev"
    managed_by    = "terraform"
  }

  service_accounts = [
    {
      account_id = "sa-shared-gke-accessor"
      ksa_name   = "ksa-shared-gke-accessor"
    },
    {
      account_id  = "ml-modeling-sa"
      ksa_name    = "ml-modeling-ksa"
      permissions = ["roles/aiplatform.user"]
    }
  ]

  storage_buckets = {
    "raw-images" = {
      storage_class         = "STANDARD"
      retention_period_days = 90
      labels = {
        bucket_purpose = "raw-images"
      }
      lifecycle_rules = []
    }
    "artifacts" = {
      storage_class         = "STANDARD"
      versioning_enabled    = true
      retention_period_days = null
      labels = {
        bucket_purpose = "artifacts"
      }
    }
    "telemetry" = {
      location      = "us-central1"
      storage_class = "STANDARD"
      labels = {
        bucket_purpose = "telemetry"
      }
      lifecycle_rules = [
        {
          action = {
            type          = "SetStorageClass"
            storage_class = "COLDLINE"
          }
          condition = {
            age = 90
          }
        },
        {
          action = {
            type = "Delete"
          }
          condition = {
            age = 365
          }
        },
        {
          action = {
            type = "AbortIncompleteMultipartUpload"
          }
          condition = {
            age = 7
          }
        }
      ]
    }
  }
}

# --- Plan Verification: Default Provisioning, Custom Overrides & Empty Defaults ---

run "verify_ml_modeling_tenant_provisioning" {
  command = plan

  assert {
    condition     = output.tenant_namespace == "workspace-prj-ml-vision-test-dev"
    error_message = "tenant_namespace must default to workspace-<project_id>"
  }

  assert {
    condition     = output.workload_identity_members["sa-shared-gke-accessor"] == "serviceAccount:prj-ai-platform-hub.svc.id.goog[workspace-prj-ml-vision-test-dev/ksa-shared-gke-accessor]"
    error_message = "Cluster Accessor Workload Identity member principal string is incorrect"
  }

  assert {
    condition     = output.workload_identity_members["ml-modeling-sa"] == "serviceAccount:prj-ai-platform-hub.svc.id.goog[workspace-prj-ml-vision-test-dev/ml-modeling-ksa]"
    error_message = "ML Runner Workload Identity member principal string is incorrect"
  }

  assert {
    condition     = length(google_service_account.sas) == 2
    error_message = "Exactly two service accounts must be planned"
  }

  assert {
    condition     = length(google_project_iam_member.sa_roles) == 1
    error_message = "Exactly one project IAM role binding must be planned"
  }

  assert {
    condition     = length(google_service_account_iam_member.workload_identity_bindings) == 2
    error_message = "Each service account must receive a Workload Identity binding when gke_hub_project_id is set"
  }

  assert {
    condition     = length(google_storage_bucket.buckets) == 3 && output.bucket_names["raw-images"] == "prj-ml-vision-test-dev-raw-images" && output.bucket_names["artifacts"] == "prj-ml-vision-test-dev-artifacts" && output.bucket_names["telemetry"] == "prj-ml-vision-test-dev-telemetry"
    error_message = "All three parameterized storage_buckets must be planned directly via google_storage_bucket.buckets with default <project_id>-<key> naming."
  }

  assert {
    condition = alltrue([
      for bucket_key, bucket in google_storage_bucket.buckets :
      bucket.uniform_bucket_level_access == true &&
      bucket.public_access_prevention == "enforced" &&
      bucket.force_destroy == false &&
      bucket.labels["cost_center"] == "ai-platform" &&
      bucket.labels["business_unit"] == "ml-platform" &&
      bucket.labels["owner"] == "platform-engineering" &&
      bucket.labels["environment"] == "dev" &&
      bucket.labels["project_id"] == "prj-ml-vision-test-dev" &&
      bucket.labels["managed_by"] == "terraform" &&
      bucket.labels["bucket_purpose"] == bucket_key
    ])
    error_message = "All provisioned buckets must enforce security guardrails and merge module-level and per-bucket labels."
  }

  assert {
    condition     = google_storage_bucket.buckets["artifacts"].location == "US" && google_storage_bucket.buckets["telemetry"].location == "US-CENTRAL1"
    error_message = "Bucket location must default to var.default_location (US) when omitted and use per-bucket override (US-CENTRAL1) when specified."
  }

  assert {
    condition     = google_storage_bucket.buckets["artifacts"].versioning[0].enabled == true && google_storage_bucket.buckets["raw-images"].versioning[0].enabled == false
    error_message = "Artifacts bucket must enable versioning while raw-images disables it by default."
  }

  assert {
    condition     = google_storage_bucket.buckets["raw-images"].retention_policy[0].retention_period == 7776000 && google_storage_bucket.buckets["raw-images"].retention_policy[0].is_locked == false && length(google_storage_bucket.buckets["artifacts"].retention_policy) == 0
    error_message = "Bucket with retention_period_days = 90 must set retention_period = 7776000 (90 * 86400) and is_locked = false, while retention_period_days = null must omit retention_policy."
  }

  assert {
    condition     = length(google_storage_bucket.buckets["raw-images"].lifecycle_rule) == 1 && one(google_storage_bucket.buckets["raw-images"].lifecycle_rule[0].action).type == "AbortIncompleteMultipartUpload" && one(google_storage_bucket.buckets["raw-images"].lifecycle_rule[0].condition).age == 7
    error_message = "Bucket with empty lifecycle_rules must fall back inline to a 7-day AbortIncompleteMultipartUpload rule."
  }

  assert {
    condition     = length(google_storage_bucket.buckets["telemetry"].lifecycle_rule) == 3 && one(google_storage_bucket.buckets["telemetry"].lifecycle_rule[0].action).type == "SetStorageClass" && one(google_storage_bucket.buckets["telemetry"].lifecycle_rule[0].action).storage_class == "COLDLINE" && one(google_storage_bucket.buckets["telemetry"].lifecycle_rule[0].condition).age == 90 && one(google_storage_bucket.buckets["telemetry"].lifecycle_rule[1].action).type == "Delete" && one(google_storage_bucket.buckets["telemetry"].lifecycle_rule[1].condition).age == 365 && one(google_storage_bucket.buckets["telemetry"].lifecycle_rule[2].action).type == "AbortIncompleteMultipartUpload" && one(google_storage_bucket.buckets["telemetry"].lifecycle_rule[2].condition).age == 7
    error_message = "Telemetry bucket must render custom lifecycle rules including 90-day COLDLINE transition, 365-day Delete, and 7-day AbortIncompleteMultipartUpload."
  }

  assert {
    condition     = output.bucket_urls["raw-images"] == "gs://prj-ml-vision-test-dev-raw-images" && output.bucket_self_links["raw-images"] == "https://www.googleapis.com/storage/v1/b/prj-ml-vision-test-dev-raw-images"
    error_message = "bucket_urls and bucket_self_links outputs must resolve directly from google_storage_bucket.buckets."
  }

  assert {
    condition     = length(google_storage_bucket_iam_member.central_mlflow_admin) == 0 && length(google_storage_bucket_iam_member.ml_runner_artifacts_admin) == 0 && length(google_secret_manager_secret.mlflow_uri) == 0 && length(output.mlflow_artifact_roots) == 0 && length(output.mlflow_secret_ids) == 0 && output.mlflow_artifact_root == null && output.mlflow_secret_id == null
    error_message = "MLflow resources and IAM bindings must not be planned by default when mlflow_integrations is empty."
  }

  assert {
    condition     = length(google_storage_bucket_iam_member.voxel_raw_images_viewer) == 0 && output.voxel_bridge_configured == false
    error_message = "Voxel 51 raw-images bucket IAM binding must not be planned by default when voxel_integration.enabled is false."
  }
}

run "verify_ml_modeling_tenant_custom_overrides" {
  command = plan

  variables {
    tenant_namespace = "custom-namespace"
    default_location = "us-central1"

    labels = {
      cost_center = "cc-9000"
      workload    = "computer-vision"
    }

    storage_buckets = {
      "raw-images" = {
        name                  = "bkt-team-alpha-raw-images"
        storage_class         = "NEARLINE"
        force_destroy         = true
        retention_period_days = 90
        retention_is_locked   = true
        kms_key_name          = null
        labels = {
          cost_center = "cc-override-9999"
          tier        = "bronze"
        }
      }
      "artifacts" = {
        name               = "bkt-team-alpha-artifacts"
        versioning_enabled = true
        kms_key_name       = "projects/prj-sec-kms/locations/us/keyRings/kr-ml/cryptoKeys/cmek-artifacts"
        lifecycle_rules = [
          {
            action = {
              type = "Delete"
            }
            condition = {
              with_state                 = "ARCHIVED"
              num_newer_versions         = 3
              days_since_noncurrent_time = 30
              matches_prefix             = ["logs/"]
              matches_suffix             = [".tmp"]
              matches_storage_class      = ["STANDARD"]
              created_before             = "2026-01-01"
            }
          }
        ]
      }
    }

    service_accounts = [
      {
        account_id = "sa-custom-accessor"
        ksa_name   = "ksa-custom-accessor"
      },
      {
        # ksa_name omitted: must default to account_id
        account_id = "sa-runner-custom"
      }
    ]
  }

  assert {
    condition     = output.tenant_namespace == "custom-namespace"
    error_message = "Custom tenant_namespace override not applied"
  }

  assert {
    condition     = output.workload_identity_members["sa-custom-accessor"] == "serviceAccount:prj-ai-platform-hub.svc.id.goog[custom-namespace/ksa-custom-accessor]"
    error_message = "Custom ksa_name Workload Identity member principal for cluster accessor is incorrect"
  }

  assert {
    condition     = output.workload_identity_members["sa-runner-custom"] == "serviceAccount:prj-ai-platform-hub.svc.id.goog[custom-namespace/sa-runner-custom]"
    error_message = "ksa_name must default to account_id when omitted"
  }

  assert {
    condition     = length(output.buckets) == 2 && output.bucket_names["raw-images"] == "bkt-team-alpha-raw-images" && output.bucket_names["artifacts"] == "bkt-team-alpha-artifacts"
    error_message = "Custom storage_buckets override must provision only the specified buckets."
  }

  assert {
    condition     = output.buckets["raw-images"].location == "US-CENTRAL1" && output.buckets["raw-images"].storage_class == "NEARLINE" && output.buckets["raw-images"].force_destroy == true && output.bucket_urls["raw-images"] == "gs://bkt-team-alpha-raw-images" && output.bucket_self_links["raw-images"] == "https://www.googleapis.com/storage/v1/b/bkt-team-alpha-raw-images"
    error_message = "Custom storage_buckets must resolve default_location, storage_class, force_destroy, bucket_names, bucket_urls, and bucket_self_links accurately."
  }

  assert {
    condition     = output.buckets["raw-images"].retention_policy[0].retention_period == 7776000 && output.buckets["raw-images"].retention_policy[0].is_locked == true && output.buckets["raw-images"].labels["cost_center"] == "cc-override-9999" && output.buckets["raw-images"].labels["workload"] == "computer-vision" && output.buckets["raw-images"].labels["tier"] == "bronze"
    error_message = "Custom storage_buckets must apply retention_period in seconds, retention_is_locked, and allow per-bucket labels to override colliding module-level labels."
  }

  assert {
    condition     = one(output.buckets["artifacts"].lifecycle_rule[0].condition).with_state == "ARCHIVED" && one(output.buckets["artifacts"].lifecycle_rule[0].condition).num_newer_versions == 3 && one(output.buckets["artifacts"].lifecycle_rule[0].condition).days_since_noncurrent_time == 30 && one(output.buckets["artifacts"].lifecycle_rule[0].condition).created_before == "2026-01-01" && contains(one(output.buckets["artifacts"].lifecycle_rule[0].condition).matches_prefix, "logs/") && contains(one(output.buckets["artifacts"].lifecycle_rule[0].condition).matches_suffix, ".tmp") && contains(one(output.buckets["artifacts"].lifecycle_rule[0].condition).matches_storage_class, "STANDARD")
    error_message = "Custom lifecycle_rules must propagate non-age condition attributes (with_state, num_newer_versions, days_since_noncurrent_time, created_before, matches_prefix, matches_suffix, matches_storage_class)."
  }

  assert {
    condition     = length(google_storage_bucket.buckets["raw-images"].encryption) == 0 && google_storage_bucket.buckets["artifacts"].encryption[0].default_kms_key_name == "projects/prj-sec-kms/locations/us/keyRings/kr-ml/cryptoKeys/cmek-artifacts"
    error_message = "Google-managed encryption must be used when kms_key_name is null, and CMEK encryption block must be rendered when kms_key_name is set."
  }
}

run "verify_empty_defaults_and_optional_gke_hub" {
  command = plan

  variables {
    gke_hub_project_id = ""
    service_accounts = [
      {
        account_id = "ml-modeling-sa"
      }
    ]
    storage_buckets = {}
  }

  assert {
    condition     = length(google_service_account.sas) == 1
    error_message = "Service account must still be provisioned when gke_hub_project_id is empty"
  }

  assert {
    condition     = length(google_service_account_iam_member.workload_identity_bindings) == 0 && output.workload_identity_members["ml-modeling-sa"] == null
    error_message = "GKE Workload Identity bindings must be skipped when gke_hub_project_id is empty"
  }

  assert {
    condition     = length(google_storage_bucket.buckets) == 0 && length(output.buckets) == 0
    error_message = "No storage buckets should be planned when storage_buckets is empty (module default)"
  }
}

# --- Input Validation Tests: Reject Invalid Configurations ---

run "verify_duplicate_account_id_validation" {
  command = plan

  variables {
    service_accounts = [
      { account_id = "sa-dup" },
      { account_id = "sa-dup" }
    ]
  }

  expect_failures = [
    var.service_accounts
  ]
}

run "verify_invalid_project_id_validation" {
  command = plan

  variables {
    project_id = "INVALID_PROJECT_ID!"
  }

  expect_failures = [
    var.project_id
  ]
}

run "reject_whitespace_default_location" {
  command = plan

  variables {
    default_location = "   "
  }

  expect_failures = [
    var.default_location
  ]
}

run "reject_invalid_root_labels" {
  command = plan

  variables {
    project_id = "prj-ml-vision-test-dev"
    labels = {
      cost_center = "INVALID_UPPERCASE"
    }
  }

  expect_failures = [
    var.labels,
  ]
}

run "reject_invalid_bucket_name" {
  command = plan

  variables {
    project_id = "prj-ml-vision-test-dev"
    storage_buckets = {
      "Invalid_Bucket" = {
        name = "Invalid_Bucket"
      }
    }
  }

  expect_failures = [
    var.storage_buckets,
  ]
}

run "reject_valid_key_with_invalid_explicit_bucket_name" {
  command = plan

  variables {
    project_id = "prj-ml-vision-test-dev"
    storage_buckets = {
      "raw-images" = {
        name = "goog-reserved-prefix-bucket"
      }
    }
  }

  expect_failures = [
    var.storage_buckets,
  ]
}

run "reject_duplicate_effective_bucket_names" {
  command = plan

  variables {
    project_id = "prj-ml-vision-test-dev"
    storage_buckets = {
      "raw-images" = {
        name = "bkt-shared-collision"
      }
      "artifacts" = {
        name = "bkt-shared-collision"
      }
    }
  }

  expect_failures = [
    var.storage_buckets,
  ]
}

run "reject_invalid_per_bucket_labels" {
  command = plan

  variables {
    project_id = "prj-ml-vision-test-dev"
    storage_buckets = {
      "raw-images" = {
        labels = {
          "Invalid_Key" = "UPPERCASE_VALUE"
        }
      }
    }
  }

  expect_failures = [
    var.storage_buckets,
  ]
}

run "reject_invalid_kms_key_name" {
  command = plan

  variables {
    project_id = "prj-ml-vision-test-dev"
    storage_buckets = {
      "raw-images" = {
        kms_key_name = "invalid-kms-key-format"
      }
    }
  }

  expect_failures = [
    var.storage_buckets,
  ]
}

run "reject_retention_locked_without_retention_period" {
  command = plan

  variables {
    project_id = "prj-ml-vision-test-dev"
    storage_buckets = {
      "raw-images" = {
        retention_period_days = null
        retention_is_locked   = true
      }
    }
  }

  expect_failures = [
    var.storage_buckets,
  ]
}

run "reject_invalid_storage_class" {
  command = plan

  variables {
    project_id = "prj-ml-vision-test-dev"
    storage_buckets = {
      "raw-images" = {
        storage_class = "GLACIER"
      }
    }
  }

  expect_failures = [
    var.storage_buckets,
  ]
}

run "reject_non_positive_retention_period_days" {
  command = plan

  variables {
    project_id = "prj-ml-vision-test-dev"
    storage_buckets = {
      "raw-images" = {
        retention_period_days = 0
      }
    }
  }

  expect_failures = [
    var.storage_buckets,
  ]
}

run "reject_invalid_lifecycle_action" {
  command = plan

  variables {
    project_id = "prj-ml-vision-test-dev"
    storage_buckets = {
      "raw-images" = {
        lifecycle_rules = [
          {
            action = {
              type = "UnsupportedAction"
            }
            condition = {
              age = 30
            }
          }
        ]
      }
    }
  }

  expect_failures = [
    var.storage_buckets,
  ]
}

run "reject_set_storage_class_without_valid_target_class" {
  command = plan

  variables {
    project_id = "prj-ml-vision-test-dev"
    storage_buckets = {
      "raw-images" = {
        lifecycle_rules = [
          {
            action = {
              type          = "SetStorageClass"
              storage_class = "INVALID_CLASS"
            }
            condition = {
              age = 30
            }
          }
        ]
      }
    }
  }

  expect_failures = [
    var.storage_buckets,
  ]
}

run "reject_lifecycle_rule_with_empty_condition" {
  command = plan

  variables {
    project_id = "prj-ml-vision-test-dev"
    storage_buckets = {
      "raw-images" = {
        lifecycle_rules = [
          {
            action = {
              type = "Delete"
            }
            condition = {
              matches_prefix = []
            }
          }
        ]
      }
    }
  }

  expect_failures = [
    var.storage_buckets,
  ]
}

# --- Central MLflow Server Integration & Model Artifact Storage Tests ---

# Verify end-to-end MLflow bucket IAM bindings, Secret Manager resources, and outputs using default keys and SAs.
run "verify_mlflow_full_integration" {
  command = plan

  variables {
    mlflow_integrations = {
      "central" = {
        central_sa_email = "sa-mlflow-central@prj-ai-platform-hub.iam.gserviceaccount.com"
        tracking_uri     = "https://mlflow.platform.agco.internal"
      }
    }
  }

  assert {
    condition     = google_storage_bucket_iam_member.central_mlflow_admin["central"].bucket == "prj-ml-vision-test-dev-artifacts" && google_storage_bucket_iam_member.central_mlflow_admin["central"].role == "roles/storage.objectAdmin" && google_storage_bucket_iam_member.central_mlflow_admin["central"].member == "serviceAccount:sa-mlflow-central@prj-ai-platform-hub.iam.gserviceaccount.com"
    error_message = "Central MLflow SA must be granted roles/storage.objectAdmin on the tenant model artifacts bucket."
  }

  assert {
    condition     = google_storage_bucket_iam_member.ml_runner_artifacts_admin["central"].bucket == "prj-ml-vision-test-dev-artifacts" && google_storage_bucket_iam_member.ml_runner_artifacts_admin["central"].role == "roles/storage.objectAdmin" && google_storage_bucket_iam_member.ml_runner_artifacts_admin["central"].member == "serviceAccount:ml-modeling-sa@prj-ml-vision-test-dev.iam.gserviceaccount.com"
    error_message = "Tenant ml-modeling-sa must be granted roles/storage.objectAdmin on the tenant model artifacts bucket."
  }

  assert {
    condition     = google_secret_manager_secret.mlflow_uri["central"].secret_id == "mlflow-tracking-uri" && google_secret_manager_secret.mlflow_uri["central"].project == "prj-ml-vision-test-dev" && length(google_secret_manager_secret.mlflow_uri["central"].replication[0].auto) == 1 && google_secret_manager_secret.mlflow_uri["central"].labels["cost_center"] == "ai-platform"
    error_message = "mlflow-tracking-uri secret must be created in the tenant project with automatic replication and module labels."
  }

  assert {
    condition     = nonsensitive(google_secret_manager_secret_version.mlflow_uri_version["central"].secret_data) == "https://mlflow.platform.agco.internal"
    error_message = "mlflow-tracking-uri secret version must store tracking_uri."
  }

  assert {
    condition     = google_secret_manager_secret_iam_member.mlflow_uri_ml_runner_accessor["central"].secret_id == "mlflow-tracking-uri" && google_secret_manager_secret_iam_member.mlflow_uri_ml_runner_accessor["central"].role == "roles/secretmanager.secretAccessor" && google_secret_manager_secret_iam_member.mlflow_uri_ml_runner_accessor["central"].member == "serviceAccount:ml-modeling-sa@prj-ml-vision-test-dev.iam.gserviceaccount.com"
    error_message = "ml-modeling-sa must be granted roles/secretmanager.secretAccessor on mlflow-tracking-uri."
  }

  assert {
    condition     = google_secret_manager_secret_iam_member.mlflow_uri_cluster_accessor["central"].secret_id == "mlflow-tracking-uri" && google_secret_manager_secret_iam_member.mlflow_uri_cluster_accessor["central"].role == "roles/secretmanager.secretAccessor" && google_secret_manager_secret_iam_member.mlflow_uri_cluster_accessor["central"].member == "serviceAccount:sa-shared-gke-accessor@prj-ml-vision-test-dev.iam.gserviceaccount.com"
    error_message = "sa-shared-gke-accessor must be granted roles/secretmanager.secretAccessor on mlflow-tracking-uri."
  }

  assert {
    condition     = output.mlflow_artifact_roots["central"] == "gs://prj-ml-vision-test-dev-artifacts/" && output.mlflow_secret_ids["central"] == "projects/prj-ml-vision-test-dev/secrets/mlflow-tracking-uri" && output.mlflow_artifact_root == "gs://prj-ml-vision-test-dev-artifacts/" && output.mlflow_secret_id == "projects/prj-ml-vision-test-dev/secrets/mlflow-tracking-uri"
    error_message = "Outputs mlflow_artifact_roots, mlflow_secret_ids, mlflow_artifact_root, and mlflow_secret_id must resolve accurately when MLflow integration is configured."
  }
}

# Verify custom bucket key, custom secret ID, custom service account IDs, and per-integration label merging.
run "verify_mlflow_custom_keys_sas_and_labels" {
  command = plan

  variables {
    storage_buckets = {
      "model-weights" = {
        storage_class      = "STANDARD"
        versioning_enabled = true
      }
    }
    service_accounts = [
      {
        account_id = "sa-custom-accessor"
      },
      {
        account_id = "sa-custom-runner"
      }
    ]
    mlflow_integrations = {
      "custom" = {
        central_sa_email               = "sa-mlflow-central@prj-ai-platform-hub.iam.gserviceaccount.com"
        tracking_uri                   = "https://mlflow.platform.agco.internal:5000/tracking"
        artifacts_bucket_key           = "model-weights"
        secret_id                      = "custom-mlflow-tracking-uri"
        ml_runner_sa_account_id        = "sa-custom-runner"
        cluster_accessor_sa_account_id = "sa-custom-accessor"
        labels = {
          component = "mlflow"
        }
      }
    }
  }

  assert {
    condition     = google_storage_bucket_iam_member.central_mlflow_admin["custom"].bucket == "prj-ml-vision-test-dev-model-weights" && google_storage_bucket_iam_member.ml_runner_artifacts_admin["custom"].bucket == "prj-ml-vision-test-dev-model-weights" && google_storage_bucket_iam_member.ml_runner_artifacts_admin["custom"].member == "serviceAccount:sa-custom-runner@prj-ml-vision-test-dev.iam.gserviceaccount.com"
    error_message = "Custom artifacts_bucket_key and ml_runner_sa_account_id must resolve target bucket and runner SA principal."
  }

  assert {
    condition     = google_secret_manager_secret.mlflow_uri["custom"].secret_id == "custom-mlflow-tracking-uri" && google_secret_manager_secret.mlflow_uri["custom"].labels["component"] == "mlflow" && google_secret_manager_secret.mlflow_uri["custom"].labels["cost_center"] == "ai-platform"
    error_message = "Custom secret_id and merged per-integration labels must be applied to google_secret_manager_secret.mlflow_uri."
  }

  assert {
    condition     = google_secret_manager_secret_iam_member.mlflow_uri_ml_runner_accessor["custom"].member == "serviceAccount:sa-custom-runner@prj-ml-vision-test-dev.iam.gserviceaccount.com" && google_secret_manager_secret_iam_member.mlflow_uri_cluster_accessor["custom"].member == "serviceAccount:sa-custom-accessor@prj-ml-vision-test-dev.iam.gserviceaccount.com"
    error_message = "Custom ml_runner_sa_account_id and cluster_accessor_sa_account_id must be granted secretAccessor on the custom secret."
  }

  assert {
    condition     = output.mlflow_artifact_roots["custom"] == "gs://prj-ml-vision-test-dev-model-weights/" && output.mlflow_secret_ids["custom"] == "projects/prj-ml-vision-test-dev/secrets/custom-mlflow-tracking-uri" && output.mlflow_artifact_root == "gs://prj-ml-vision-test-dev-model-weights/" && output.mlflow_secret_id == "projects/prj-ml-vision-test-dev/secrets/custom-mlflow-tracking-uri"
    error_message = "Outputs must reflect custom bucket and custom secret_id."
  }
}

# Verify explicit artifacts_bucket_name override (when storage_buckets is empty) and fallback to sa-cluster-accessor.
run "verify_mlflow_bucket_name_override_and_cluster_accessor_fallback" {
  command = plan

  variables {
    storage_buckets = {}
    service_accounts = [
      {
        account_id = "sa-cluster-accessor"
      },
      {
        account_id = "ml-modeling-sa"
      }
    ]
    mlflow_integrations = {
      "central" = {
        central_sa_email      = "sa-mlflow-central@prj-ai-platform-hub.iam.gserviceaccount.com"
        tracking_uri          = "https://mlflow.platform.agco.internal:5000/tracking"
        artifacts_bucket_name = "prj-ml-vision-test-dev-model-artifacts"
      }
    }
  }

  assert {
    condition     = google_storage_bucket_iam_member.central_mlflow_admin["central"].bucket == "prj-ml-vision-test-dev-model-artifacts" && google_storage_bucket_iam_member.ml_runner_artifacts_admin["central"].bucket == "prj-ml-vision-test-dev-model-artifacts" && output.mlflow_artifact_root == "gs://prj-ml-vision-test-dev-model-artifacts/"
    error_message = "Explicit artifacts_bucket_name override must be used for bucket IAM bindings and mlflow_artifact_root output."
  }

  assert {
    condition     = google_secret_manager_secret_iam_member.mlflow_uri_cluster_accessor["central"].member == "serviceAccount:sa-cluster-accessor@prj-ml-vision-test-dev.iam.gserviceaccount.com"
    error_message = "Cluster accessor secret IAM binding must support sa-cluster-accessor when sa-shared-gke-accessor is not present."
  }
}

# Precondition failure tests: ensure missing buckets or missing service accounts fail at plan time.
run "reject_mlflow_missing_artifacts_bucket" {
  command = plan

  variables {
    storage_buckets = {}
    mlflow_integrations = {
      "central" = {
        central_sa_email = "sa-mlflow-central@prj-ai-platform-hub.iam.gserviceaccount.com"
        tracking_uri     = "https://mlflow.platform.agco.internal"
      }
    }
  }

  expect_failures = [
    google_storage_bucket_iam_member.central_mlflow_admin["central"],
    google_storage_bucket_iam_member.ml_runner_artifacts_admin["central"],
  ]
}

run "reject_mlflow_missing_ml_runner_sa" {
  command = plan

  variables {
    service_accounts = [
      {
        account_id = "sa-shared-gke-accessor"
      }
    ]
    mlflow_integrations = {
      "central" = {
        central_sa_email = "sa-mlflow-central@prj-ai-platform-hub.iam.gserviceaccount.com"
        tracking_uri     = "https://mlflow.platform.agco.internal"
      }
    }
  }

  expect_failures = [
    google_storage_bucket_iam_member.ml_runner_artifacts_admin["central"],
    google_secret_manager_secret_iam_member.mlflow_uri_ml_runner_accessor["central"],
  ]
}

run "reject_mlflow_missing_cluster_accessor_sa" {
  command = plan

  variables {
    service_accounts = [
      {
        account_id = "ml-modeling-sa"
      }
    ]
    mlflow_integrations = {
      "central" = {
        central_sa_email = "sa-mlflow-central@prj-ai-platform-hub.iam.gserviceaccount.com"
        tracking_uri     = "https://mlflow.platform.agco.internal"
      }
    }
  }

  expect_failures = [
    google_secret_manager_secret_iam_member.mlflow_uri_cluster_accessor["central"],
  ]
}

# Input validation failure tests: ensure malformed emails, non-HTTPS/invalid URLs, and invalid bucket/SA identifiers are rejected.
run "reject_invalid_central_mlflow_sa_email" {
  command = plan

  variables {
    mlflow_integrations = {
      "central" = {
        central_sa_email = "not-a-gcp-service-account@example.com"
        tracking_uri     = "https://mlflow.platform.agco.internal"
      }
    }
  }

  expect_failures = [
    var.mlflow_integrations,
  ]
}

run "reject_insecure_http_central_mlflow_tracking_uri" {
  command = plan

  variables {
    mlflow_integrations = {
      "central" = {
        central_sa_email = "sa-mlflow-central@prj-ai-platform-hub.iam.gserviceaccount.com"
        tracking_uri     = "http://mlflow.platform.agco.internal"
      }
    }
  }

  expect_failures = [
    var.mlflow_integrations,
  ]
}

run "reject_whitespace_or_invalid_port_in_mlflow_tracking_uri" {
  command = plan

  variables {
    mlflow_integrations = {
      "central" = {
        central_sa_email = "sa-mlflow-central@prj-ai-platform-hub.iam.gserviceaccount.com"
        tracking_uri     = "https://mlflow.platform.agco.internal:99999/invalid path"
      }
    }
  }

  expect_failures = [
    var.mlflow_integrations,
  ]
}

run "reject_invalid_artifacts_bucket_name" {
  command = plan

  variables {
    mlflow_integrations = {
      "central" = {
        central_sa_email      = "sa-mlflow-central@prj-ai-platform-hub.iam.gserviceaccount.com"
        tracking_uri          = "https://mlflow.platform.agco.internal"
        artifacts_bucket_name = "gs://invalid-prefix-bucket"
      }
    }
  }

  expect_failures = [
    var.mlflow_integrations,
  ]
}

run "reject_invalid_artifacts_bucket_key" {
  command = plan

  variables {
    mlflow_integrations = {
      "central" = {
        central_sa_email     = "sa-mlflow-central@prj-ai-platform-hub.iam.gserviceaccount.com"
        tracking_uri         = "https://mlflow.platform.agco.internal"
        artifacts_bucket_key = "INVALID_UPPERCASE_KEY"
      }
    }
  }

  expect_failures = [
    var.mlflow_integrations,
  ]
}

run "reject_invalid_mlflow_sa_account_ids" {
  command = plan

  variables {
    mlflow_integrations = {
      "central" = {
        central_sa_email        = "sa-mlflow-central@prj-ai-platform-hub.iam.gserviceaccount.com"
        tracking_uri            = "https://mlflow.platform.agco.internal"
        ml_runner_sa_account_id = "bad"
      }
    }
  }

  expect_failures = [
    var.mlflow_integrations,
  ]
}

# --- Story 9.6: Voxel 51 Cross-Project Raw Images Data Bridge Tests ---

run "verify_voxel_raw_images_bridge" {
  command = plan

  variables {
    voxel_integration = {
      enabled  = true
      sa_email = "sa-voxel@prj-ai-platform-hub.iam.gserviceaccount.com"
    }
  }

  assert {
    condition     = length(google_storage_bucket_iam_member.voxel_raw_images_viewer) == 1 && google_storage_bucket_iam_member.voxel_raw_images_viewer[0].bucket == "prj-ml-vision-test-dev-raw-images" && google_storage_bucket_iam_member.voxel_raw_images_viewer[0].role == "roles/storage.objectViewer" && google_storage_bucket_iam_member.voxel_raw_images_viewer[0].member == "serviceAccount:sa-voxel@prj-ai-platform-hub.iam.gserviceaccount.com"
    error_message = "Voxel 51 SA must be granted roles/storage.objectViewer strictly on the tenant raw-images bucket."
  }

  assert {
    condition     = output.voxel_bridge_configured == true
    error_message = "voxel_bridge_configured must be true when the Voxel 51 raw-images bucket bridge is active."
  }
}

run "verify_voxel_disabled_ignores_inputs" {
  command = plan

  variables {
    voxel_integration = {
      enabled  = false
      sa_email = "sa-voxel@prj-ai-platform-hub.iam.gserviceaccount.com"
    }
  }

  assert {
    condition     = length(google_storage_bucket_iam_member.voxel_raw_images_viewer) == 0 && output.voxel_bridge_configured == false
    error_message = "When voxel_integration.enabled is false, zero Voxel bucket IAM bindings must be planned even if sa_email is populated."
  }
}

run "reject_voxel_enabled_without_sa_email" {
  command = plan

  variables {
    voxel_integration = {
      enabled  = true
      sa_email = ""
    }
  }

  expect_failures = [
    var.voxel_integration,
  ]
}

run "reject_voxel_enabled_with_whitespace_sa_email" {
  command = plan

  variables {
    voxel_integration = {
      enabled  = true
      sa_email = "   "
    }
  }

  expect_failures = [
    var.voxel_integration,
  ]
}

run "verify_voxel_bucket_name_override" {
  command = plan

  variables {
    voxel_integration = {
      enabled                = true
      sa_email               = "sa-voxel@prj-ai-platform-hub.iam.gserviceaccount.com"
      raw_images_bucket_name = "bkt-custom-raw-images"
    }
    storage_buckets = {}
  }

  assert {
    condition     = length(google_storage_bucket_iam_member.voxel_raw_images_viewer) == 1 && google_storage_bucket_iam_member.voxel_raw_images_viewer[0].bucket == "bkt-custom-raw-images" && output.voxel_bridge_configured == true
    error_message = "Explicit voxel_integration.raw_images_bucket_name override must be used when storage_buckets is empty."
  }
}

run "verify_voxel_custom_raw_images_bucket_key" {
  command = plan

  variables {
    voxel_integration = {
      enabled               = true
      sa_email              = "sa-voxel@prj-ai-platform-hub.iam.gserviceaccount.com"
      raw_images_bucket_key = "artifacts"
    }
  }

  assert {
    condition     = length(google_storage_bucket_iam_member.voxel_raw_images_viewer) == 1 && google_storage_bucket_iam_member.voxel_raw_images_viewer[0].bucket == "prj-ml-vision-test-dev-artifacts" && output.voxel_bridge_configured == true
    error_message = "Custom voxel_integration.raw_images_bucket_key must resolve to the matching bucket in var.storage_buckets."
  }
}

run "reject_voxel_missing_raw_images_bucket" {
  command = plan

  variables {
    voxel_integration = {
      enabled  = true
      sa_email = "sa-voxel@prj-ai-platform-hub.iam.gserviceaccount.com"
    }
    storage_buckets = {}
  }

  expect_failures = [
    var.voxel_integration,
  ]
}

run "reject_invalid_voxel_sa_email" {
  command = plan

  variables {
    voxel_integration = {
      sa_email = "invalid-email-address"
    }
  }

  expect_failures = [
    var.voxel_integration,
  ]
}

run "reject_invalid_raw_images_bucket_key" {
  command = plan

  variables {
    voxel_integration = {
      raw_images_bucket_key = "INVALID_BUCKET_KEY"
    }
  }

  expect_failures = [
    var.voxel_integration,
  ]
}

run "reject_invalid_raw_images_bucket_name" {
  command = plan

  variables {
    voxel_integration = {
      raw_images_bucket_name = "gs://invalid-uri-prefix"
    }
  }

  expect_failures = [
    var.voxel_integration,
  ]
}

# --- Vertex AI Pipeline Readiness: Path 2b WIF, Self actAs, Impersonators & FiftyOne Secret Tests ---

run "adopt_precreated_sa_wif_self_act_as_and_impersonators" {
  command = plan

  variables {
    wif_project_number = "123456789012"
    wif_pool_id        = "custom-pool"
    service_accounts = [
      {
        account_id = "sa-shared-gke-accessor"
        ksa_name   = "ksa-shared-gke-accessor"
      },
      {
        account_id              = "ml-modeling-sa"
        create_service_account  = false
        ksa_name                = "ml-modeling-ksa"
        permissions             = ["roles/aiplatform.user"]
        github_wif_repositories = ["example-org/vision-app"]
        impersonators           = ["group:grp-vision-test@example.com"]
      }
    ]
  }

  assert {
    condition     = !contains(keys(google_service_account.sas), "ml-modeling-sa")
    error_message = "Adopted service accounts (create_service_account = false) must not create a google_service_account resource."
  }

  assert {
    condition     = google_service_account_iam_member.self_act_as["ml-modeling-sa"].role == "roles/iam.serviceAccountUser" && google_service_account_iam_member.self_act_as["ml-modeling-sa"].member == "serviceAccount:ml-modeling-sa@prj-ml-vision-test-dev.iam.gserviceaccount.com"
    error_message = "ml-modeling-sa must receive default self-actAs roles/iam.serviceAccountUser binding."
  }

  assert {
    condition     = google_service_account_iam_member.github_wif_bindings["ml-modeling-sa:example-org/vision-app"].role == "roles/iam.workloadIdentityUser" && google_service_account_iam_member.github_wif_bindings["ml-modeling-sa:example-org/vision-app"].member == "principalSet://iam.googleapis.com/projects/123456789012/locations/global/workloadIdentityPools/custom-pool/attribute.repository/example-org/vision-app"
    error_message = "GitHub WIF fallback binding must grant roles/iam.workloadIdentityUser to the configured pool principalSet when github_wif_allowed_environments is empty."
  }

  assert {
    condition     = google_service_account_iam_member.impersonator_bindings["ml-modeling-sa:group:grp-vision-test@example.com"].role == "roles/iam.serviceAccountTokenCreator" && google_service_account_iam_member.impersonator_bindings["ml-modeling-sa:group:grp-vision-test@example.com"].member == "group:grp-vision-test@example.com"
    error_message = "Impersonator binding must grant roles/iam.serviceAccountTokenCreator to the configured group."
  }

  assert {
    condition     = output.ml_runner_service_account_email == "ml-modeling-sa@prj-ml-vision-test-dev.iam.gserviceaccount.com"
    error_message = "ml_runner_service_account_email output must resolve to the adopted ml-modeling-sa email."
  }

  assert {
    condition = (
      output.service_accounts["ml-modeling-sa"].email == "ml-modeling-sa@prj-ml-vision-test-dev.iam.gserviceaccount.com" &&
      output.service_accounts["ml-modeling-sa"].member == "serviceAccount:ml-modeling-sa@prj-ml-vision-test-dev.iam.gserviceaccount.com" &&
      output.service_accounts["ml-modeling-sa"].id == "projects/prj-ml-vision-test-dev/serviceAccounts/ml-modeling-sa@prj-ml-vision-test-dev.iam.gserviceaccount.com" &&
      output.service_accounts["ml-modeling-sa"].unique_id == null &&
      output.service_accounts["ml-modeling-sa"].workload_identity_member == "serviceAccount:prj-ai-platform-hub.svc.id.goog[workspace-prj-ml-vision-test-dev/ml-modeling-ksa]"
    )
    error_message = "service_accounts output must expose deterministic attributes and unique_id == null for adopted SAs."
  }
}

run "environment_scoped_github_wif_bindings" {
  command = plan

  variables {
    wif_project_number = "123456789012"
    service_accounts = [
      {
        account_id                      = "ml-modeling-sa"
        create_service_account          = false
        github_wif_repositories         = ["example-org/vision-app"]
        github_wif_allowed_environments = ["test", "staging"]
      }
    ]
  }

  assert {
    condition     = length(google_service_account_iam_member.github_wif_bindings) == 2
    error_message = "Environment-scoped WIF must create one subject binding per allowed environment."
  }

  assert {
    condition     = google_service_account_iam_member.github_wif_bindings["ml-modeling-sa:example-org/vision-app:env:test"].member == "principal://iam.googleapis.com/projects/123456789012/locations/global/workloadIdentityPools/shared-pool/subject/repo:example-org/vision-app:environment:test"
    error_message = "Test environment WIF binding must use the environment-scoped subject principal."
  }

  assert {
    condition     = google_service_account_iam_member.github_wif_bindings["ml-modeling-sa:example-org/vision-app:env:staging"].member == "principal://iam.googleapis.com/projects/123456789012/locations/global/workloadIdentityPools/shared-pool/subject/repo:example-org/vision-app:environment:staging"
    error_message = "Staging environment WIF binding must use the environment-scoped subject principal."
  }
}

run "mlflow_integration_with_adopted_sa" {
  command = plan

  variables {
    service_accounts = [
      {
        account_id = "sa-cluster-accessor"
        ksa_name   = "ksa-cluster-accessor"
      },
      {
        account_id             = "ml-modeling-sa"
        create_service_account = false
        ksa_name               = "ml-modeling-ksa"
      }
    ]
    mlflow_integrations = {
      "central" = {
        central_sa_email = "sa-mlflow-central@prj-ai-platform-hub.iam.gserviceaccount.com"
        tracking_uri     = "https://mlflow.platform.example.internal"
      }
    }
  }

  assert {
    condition     = google_storage_bucket_iam_member.ml_runner_artifacts_admin["central"].member == "serviceAccount:ml-modeling-sa@prj-ml-vision-test-dev.iam.gserviceaccount.com" && google_secret_manager_secret_iam_member.mlflow_uri_ml_runner_accessor["central"].member == "serviceAccount:ml-modeling-sa@prj-ml-vision-test-dev.iam.gserviceaccount.com"
    error_message = "mlflow_integrations must bind adopted ml-modeling-sa cleanly for both bucket and secret IAM."
  }
}

run "self_act_as_defaults_and_overrides" {
  command = plan

  variables {
    service_accounts = [
      {
        account_id        = "ml-modeling-sa"
        allow_self_act_as = false
      },
      {
        account_id = "sa-non-runner"
      },
      {
        account_id        = "sa-custom-runner"
        allow_self_act_as = true
      }
    ]
  }

  assert {
    condition     = length(google_service_account_iam_member.self_act_as) == 1 && contains(keys(google_service_account_iam_member.self_act_as), "sa-custom-runner")
    error_message = "allow_self_act_as must default false on non-ml-modeling-sa SAs, honor explicit false on ml-modeling-sa, and honor explicit true on custom SAs."
  }
}

run "fiftyone_integration_provisions_secret_and_iam" {
  command = plan

  variables {
    voxel_integration = {
      enabled  = true
      sa_email = "sa-voxel@prj-ai-platform-hub.iam.gserviceaccount.com"
      mongodb_secret = {
        mongodb_uri = "  mongodb+srv://fiftyone:secret@cluster.example.net/fiftyone  "
        labels = {
          secret_purpose = "fiftyone"
        }
      }
    }
  }

  assert {
    condition     = output.voxel_bridge_configured == true && length(google_storage_bucket_iam_member.voxel_raw_images_viewer) == 1
    error_message = "voxel_integration must support enabling both the raw-images GCS bridge and mongodb_secret together."
  }

  assert {
    condition     = length(google_secret_manager_secret.fiftyone_mongodb_uri) == 1 && google_secret_manager_secret.fiftyone_mongodb_uri[0].secret_id == "fiftyone-mongodb-uri" && google_secret_manager_secret.fiftyone_mongodb_uri[0].labels["secret_purpose"] == "fiftyone" && google_secret_manager_secret.fiftyone_mongodb_uri[0].labels["cost_center"] == "ai-platform"
    error_message = "voxel_integration.mongodb_secret must provision the secret with merged module + per-secret labels."
  }

  assert {
    condition     = nonsensitive(google_secret_manager_secret_version.fiftyone_mongodb_uri_version[0].secret_data) == "mongodb+srv://fiftyone:secret@cluster.example.net/fiftyone"
    error_message = "fiftyone_mongodb_uri_version must trim surrounding whitespace from mongodb_uri."
  }

  assert {
    condition     = google_secret_manager_secret_iam_member.fiftyone_ml_runner_accessor[0].role == "roles/secretmanager.secretAccessor" && google_secret_manager_secret_iam_member.fiftyone_ml_runner_accessor[0].member == "serviceAccount:ml-modeling-sa@prj-ml-vision-test-dev.iam.gserviceaccount.com"
    error_message = "ml-modeling-sa must receive roles/secretmanager.secretAccessor on the FiftyOne secret."
  }

  assert {
    condition     = google_secret_manager_secret_iam_member.fiftyone_cluster_accessor[0].role == "roles/secretmanager.secretAccessor" && google_secret_manager_secret_iam_member.fiftyone_cluster_accessor[0].member == "serviceAccount:sa-shared-gke-accessor@prj-ml-vision-test-dev.iam.gserviceaccount.com"
    error_message = "sa-shared-gke-accessor must receive roles/secretmanager.secretAccessor on the FiftyOne secret."
  }

  assert {
    condition     = output.fiftyone_secret_id == "projects/prj-ml-vision-test-dev/secrets/fiftyone-mongodb-uri"
    error_message = "fiftyone_secret_id output must equal projects/prj-ml-vision-test-dev/secrets/fiftyone-mongodb-uri."
  }
}

run "fiftyone_cluster_accessor_fallback_and_deduplication" {
  command = plan

  variables {
    service_accounts = [
      {
        account_id = "sa-cluster-accessor"
      },
      {
        account_id = "ml-modeling-sa"
      }
    ]
    voxel_integration = {
      mongodb_secret = {
        mongodb_uri = "mongodb://fiftyone:secret@mongo.internal:27017/fiftyone"
      }
    }
  }

  assert {
    condition     = output.voxel_bridge_configured == false && length(google_storage_bucket_iam_member.voxel_raw_images_viewer) == 0
    error_message = "Configuring only voxel_integration.mongodb_secret must keep the raw-images GCS bridge disabled."
  }

  assert {
    condition     = length(google_secret_manager_secret_iam_member.fiftyone_cluster_accessor) == 1 && google_secret_manager_secret_iam_member.fiftyone_cluster_accessor[0].member == "serviceAccount:sa-cluster-accessor@prj-ml-vision-test-dev.iam.gserviceaccount.com"
    error_message = "fiftyone_cluster_accessor must automatically fall back from sa-shared-gke-accessor to sa-cluster-accessor."
  }
}

run "fiftyone_deduplicates_identical_runner_and_cluster_accessor" {
  command = plan

  variables {
    service_accounts = [
      {
        account_id = "ml-modeling-sa"
      }
    ]
    voxel_integration = {
      mongodb_secret = {
        mongodb_uri                    = "mongodb+srv://fiftyone:secret@cluster.example.net/fiftyone"
        ml_runner_sa_account_id        = "ml-modeling-sa"
        cluster_accessor_sa_account_id = "ml-modeling-sa"
      }
    }
  }

  assert {
    condition     = length(google_secret_manager_secret_iam_member.fiftyone_ml_runner_accessor) == 1 && length(google_secret_manager_secret_iam_member.fiftyone_cluster_accessor) == 0
    error_message = "When ml_runner_sa_account_id and cluster_accessor_sa_account_id resolve to the same SA, fiftyone_cluster_accessor must be omitted."
  }
}

run "staging_bucket_url_and_ml_runner_fallbacks" {
  command = plan

  variables {
    service_accounts = [
      {
        account_id = "sa-shared-gke-accessor"
      },
      {
        account_id = "sa-custom-ml-runner"
      }
    ]
    storage_buckets = {
      "staging" = {
        location      = "EU"
        storage_class = "STANDARD"
      }
      "artifacts" = {
        location      = "EU"
        storage_class = "STANDARD"
      }
    }
    mlflow_integrations = {
      "central" = {
        central_sa_email        = "sa-mlflow-central@prj-ai-platform-hub.iam.gserviceaccount.com"
        tracking_uri            = "https://mlflow.platform.example.internal"
        ml_runner_sa_account_id = "sa-custom-ml-runner"
      }
    }
  }

  assert {
    condition     = output.staging_bucket_url == "gs://prj-ml-vision-test-dev-staging"
    error_message = "staging_bucket_url must fall back to the 'staging' bucket key when 'eu-mlops-staging' is absent."
  }

  assert {
    condition     = output.ml_runner_service_account_email == "sa-custom-ml-runner@prj-ml-vision-test-dev.iam.gserviceaccount.com"
    error_message = "ml_runner_service_account_email must fall back to the primary MLflow integration runner SA when ml-modeling-sa is absent."
  }
}

run "staging_bucket_url_eu_mlops_staging_and_null_outputs" {
  command = plan

  variables {
    service_accounts = []
    storage_buckets = {
      "eu-mlops-staging" = {
        location      = "EU"
        storage_class = "STANDARD"
        labels = {
          bucket_purpose = "mlops-staging"
        }
      }
    }
  }

  assert {
    condition     = output.staging_bucket_url == "gs://prj-ml-vision-test-dev-eu-mlops-staging" && output.ml_runner_service_account_email == null && output.fiftyone_secret_id == null
    error_message = "staging_bucket_url must prefer eu-mlops-staging, and ml_runner_service_account_email / fiftyone_secret_id must be null when absent."
  }
}

run "staging_bucket_url_null_when_absent" {
  command = plan

  variables {
    storage_buckets = {}
  }

  assert {
    condition     = output.staging_bucket_url == null
    error_message = "staging_bucket_url must be null when neither eu-mlops-staging nor staging bucket is configured."
  }
}

run "reject_missing_wif_project_number_when_wif_configured" {
  command = plan

  variables {
    wif_project_number = ""
    service_accounts = [
      {
        account_id              = "ml-modeling-sa"
        github_wif_repositories = ["example-org/vision-app"]
      }
    ]
  }

  expect_failures = [
    var.wif_project_number,
  ]
}

run "reject_invalid_wif_project_number_and_pool_id" {
  command = plan

  variables {
    wif_project_number = "not-a-number"
    wif_pool_id        = "INVALID_POOL!"
  }

  expect_failures = [
    var.wif_project_number,
    var.wif_pool_id,
  ]
}

run "reject_invalid_github_wif_repository_dot_segment" {
  command = plan

  variables {
    wif_project_number = "123456789012"
    service_accounts = [
      {
        account_id              = "ml-modeling-sa"
        github_wif_repositories = ["example-org/.."]
      }
    ]
  }

  expect_failures = [
    var.service_accounts,
  ]
}

run "reject_invalid_github_wif_repository_without_slash" {
  command = plan

  variables {
    wif_project_number = "123456789012"
    service_accounts = [
      {
        account_id              = "ml-modeling-sa"
        github_wif_repositories = ["invalid-no-slash"]
      }
    ]
  }

  expect_failures = [
    var.service_accounts,
  ]
}

run "reject_empty_and_null_github_wif_repository" {
  command = plan

  variables {
    wif_project_number = "123456789012"
    service_accounts = [
      {
        account_id              = "ml-modeling-sa"
        github_wif_repositories = ["", null]
      }
    ]
  }

  expect_failures = [
    var.service_accounts,
  ]
}

run "reject_invalid_github_wif_allowed_environment" {
  command = plan

  variables {
    wif_project_number = "123456789012"
    service_accounts = [
      {
        account_id                      = "ml-modeling-sa"
        github_wif_repositories         = ["example-org/vision-app"]
        github_wif_allowed_environments = ["bad:env/name"]
      }
    ]
  }

  expect_failures = [
    var.service_accounts,
  ]
}

run "reject_invalid_impersonator_non_email" {
  command = plan

  variables {
    service_accounts = [
      {
        account_id    = "ml-modeling-sa"
        impersonators = ["user:not-an-email"]
      }
    ]
  }

  expect_failures = [
    var.service_accounts,
  ]
}

run "reject_null_fiftyone_mongodb_uri" {
  command = plan

  variables {
    voxel_integration = {
      mongodb_secret = {
        mongodb_uri = null
      }
    }
  }

  expect_failures = [
    var.voxel_integration,
  ]
}

run "reject_non_mongodb_fiftyone_uri" {
  command = plan

  variables {
    voxel_integration = {
      mongodb_secret = {
        mongodb_uri = "projects/prj-hub/secrets/fiftyone-uri/versions/latest"
      }
    }
  }

  expect_failures = [
    var.voxel_integration,
  ]
}

run "reject_fiftyone_secret_id_collision_with_mlflow" {
  command = plan

  variables {
    mlflow_integrations = {
      "central" = {
        central_sa_email = "sa-mlflow-central@prj-ai-platform-hub.iam.gserviceaccount.com"
        tracking_uri     = "https://mlflow.platform.example.internal"
        secret_id        = "shared-secret-id"
      }
    }
    voxel_integration = {
      mongodb_secret = {
        mongodb_uri = "mongodb+srv://fiftyone:secret@cluster.example.net/fiftyone"
        secret_id   = "shared-secret-id"
      }
    }
  }

  expect_failures = [
    var.voxel_integration,
  ]
}

run "reject_fiftyone_invalid_secret_id_sa_id_and_labels" {
  command = plan

  variables {
    voxel_integration = {
      mongodb_secret = {
        mongodb_uri             = "mongodb+srv://fiftyone:secret@cluster.example.net/fiftyone"
        secret_id               = "bad/secret/id"
        ml_runner_sa_account_id = "bad"
        labels = {
          "INVALID_KEY" = "val"
        }
      }
    }
  }

  expect_failures = [
    var.voxel_integration,
  ]
}

run "reject_fiftyone_missing_ml_runner_sa" {
  command = plan

  variables {
    service_accounts = [
      {
        account_id = "sa-shared-gke-accessor"
      }
    ]
    voxel_integration = {
      mongodb_secret = {
        mongodb_uri = "mongodb+srv://fiftyone:secret@cluster.example.net/fiftyone"
      }
    }
  }

  expect_failures = [
    google_secret_manager_secret_iam_member.fiftyone_ml_runner_accessor,
  ]
}

run "reject_fiftyone_missing_cluster_accessor_sa" {
  command = plan

  variables {
    service_accounts = [
      {
        account_id = "ml-modeling-sa"
      }
    ]
    voxel_integration = {
      mongodb_secret = {
        mongodb_uri = "mongodb+srv://fiftyone:secret@cluster.example.net/fiftyone"
      }
    }
  }

  expect_failures = [
    google_secret_manager_secret_iam_member.fiftyone_cluster_accessor,
  ]
}
