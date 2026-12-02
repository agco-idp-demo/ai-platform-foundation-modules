> Copyright 2026 Google. This software is provided as-is, without warranty or representation for any use or purpose. Your use of it is subject to your agreement with Google.

# ML Modeling Golden Path Module (`ml-modeling-gp`)

This Terraform module provisions and configures the core tenant foundation for AGCO AI platform workloads in a flat module layout (`locals.tf`, `storage.tf`, `sa.tf`, `mlflow.tf`, `voxel51.tf`). It handles:
1. **Parameterized Multi-Bucket Cloud Storage** (`for_each` over `var.storage_buckets` with security guardrails, retention policies, lifecycle rules, CMEK encryption, and label merging).
2. **Parameterized Service Accounts & IAM** (managed or adopted via `create_service_account = false`, self-`actAs` for Vertex AI custom jobs, GitHub Actions WIF bindings for Path 2b CI/CD, and developer/group `serviceAccountTokenCreator` impersonators).
3. **Shared Services GKE Cluster Accessor Identity** (Workload Identity keyless authentication for GKE workloads when `gke_hub_project_id` is configured).
4. **Central MLflow Server Integration & Model Artifact Storage** (`for_each` over `var.mlflow_integrations` for cross-project bucket IAM for central MLflow and `ml-modeling-sa` on the model artifacts bucket, plus `mlflow-tracking-uri` Secret Manager container and accessor IAM bindings).
5. **Voxel 51 / FiftyOne Integration** (`voxel51.tf` — controlled by `var.voxel_integration`, supporting both the cross-project raw-images GCS bucket IAM bridge (`enabled = true`) and optional `mongodb_secret` Secret Manager provisioning for `fiftyone-mongodb-uri`).

## Prerequisites

- **Terraform**: `>= 1.9.0`
- **Google Cloud Provider (`hashicorp/google`)**: `>= 5.0.0, < 7.0.0`
- **Target GCP Project**: An active tenant GCP project (with required project services such as `storage.googleapis.com`, `aiplatform.googleapis.com`, `secretmanager.googleapis.com`, and `iam.googleapis.com` enabled upstream) and optional central shared GKE hub project.

## Included Features

- **Parameterized Multi-Bucket Cloud Storage (`storage.tf`)**: Provisions `google_storage_bucket.buckets` via `for_each = var.storage_buckets` (default `{}`). Enforces `uniform_bucket_level_access = true`, `public_access_prevention = "enforced"`, and `force_destroy = false` by default; converts `retention_period_days` into seconds (`retention_period_days * 86400`); renders dynamic `lifecycle_rule` blocks with a 7-day `AbortIncompleteMultipartUpload` fallback when `lifecycle_rules` is empty; supports optional CMEK encryption (`kms_key_name`); and merges module-level `var.labels` with per-bucket `labels`.
- **Cluster Accessor & Workload Identities (`sa.tf`)**: Provisions or adopts (`create_service_account = false`) tenant Google Service Accounts, assigns project-level IAM roles, binds GKE Workload Identity (`roles/iam.workloadIdentityUser`) to Kubernetes Service Accounts in the tenant namespace on `shared-svc-cluster` when `gke_hub_project_id` is provided, grants self-`actAs` (`roles/iam.serviceAccountUser`), configures GitHub Actions OIDC WIF bindings (environment-scoped `principal://.../subject/repo:<owner>/<repo>:environment:<env>` when `github_wif_allowed_environments` is non-empty, or repository-wide `principalSet://.../attribute.repository/<owner>/<repo>` fallback — requires upstream WIF OIDC provider attribute mappings for `google.subject` and `attribute.repository`), and grants `roles/iam.serviceAccountTokenCreator` to `impersonators`. **Migration note:** flipping `create_service_account` from `true` to `false` on an existing Path 1b-managed SA plans a destroy of `google_service_account.sas["<account_id>"]` unless `terraform state rm` is executed first.
- **Central MLflow Integration (`mlflow.tf`)**: Provisions MLflow integrations via `for_each = var.mlflow_integrations` (default `{}`). Grants `roles/storage.objectAdmin` on the tenant model artifacts bucket to `central_sa_email` and `ml_runner_sa_account_id` (default `"ml-modeling-sa"`), provisions `google_secret_manager_secret` (default `"mlflow-tracking-uri"`) and `google_secret_manager_secret_version` storing `tracking_uri`, and grants `roles/secretmanager.secretAccessor` to `ml_runner_sa_account_id` and `cluster_accessor_sa_account_id` (default `"sa-shared-gke-accessor"`, with automatic fallback to `"sa-cluster-accessor"`).
- **Voxel 51 / FiftyOne Integration (`voxel51.tf`)**: Controlled by `var.voxel_integration` (default `{}`). Supports two independently toggleable capabilities:
  1. **Raw Images Data Bridge (`enabled = true`)**: Requires a valid `sa_email` and provisions an additive `google_storage_bucket_iam_member` granting `roles/storage.objectViewer` strictly on the tenant raw images GCS bucket (`raw_images_bucket_key`, default `"raw-images"`, or explicit `raw_images_bucket_name` override) to `serviceAccount:${var.voxel_integration.sa_email}`.
  2. **FiftyOne MongoDB Secret (`mongodb_secret != null`)**: When configured with a valid `mongodb://` or `mongodb+srv://` URI, provisions the `fiftyone-mongodb-uri` Secret Manager secret + version (with `create_before_destroy = true` for zero-downtime rotation) and grants `roles/secretmanager.secretAccessor` to `ml_runner_sa_account_id` and `cluster_accessor_sa_account_id` (deduplicated when both resolve to the same SA).

---

## Usage

```hcl
module "ml_modeling_gp" {
  source = "git::https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules.git//modules/cloud/gcp/ml-modeling-gp?ref=v0.2.0"

  project_id         = "prj-ml-vision-defect-test"
  gke_hub_project_id = "prj-ai-platform-hub"
  default_location   = "US"

  voxel_integration = {
    enabled  = true
    sa_email = "sa-voxel@prj-ai-platform-hub.iam.gserviceaccount.com"
  }

  labels = {
    cost_center   = "cc-1042"
    business_unit = "precision-ag"
    owner         = "vision-ml-team"
    environment   = "dev"
    project_id    = "prj-ml-vision-defect-test"
    managed_by    = "terraform"
  }

  storage_buckets = {
    "raw-images" = {
      storage_class         = "STANDARD"
      retention_period_days = 90
      labels = {
        bucket_purpose = "raw-images"
      }
    }
    "artifacts" = {
      storage_class      = "STANDARD"
      versioning_enabled = true
      labels = {
        bucket_purpose = "artifacts"
      }
    }
    "telemetry" = {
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
            type = "AbortIncompleteMultipartUpload"
          }
          condition = {
            age = 7
          }
        }
      ]
    }
  }

  service_accounts = [
    {
      account_id   = "sa-cluster-accessor"
      display_name = "Shared Services GKE Cluster Accessor SA"
      ksa_name     = "ksa-cluster-accessor"
      permissions  = []
    },
    {
      account_id   = "ml-modeling-sa"
      display_name = "Tenant ML Runner SA"
      ksa_name     = "ml-modeling-ksa"
      permissions  = ["roles/aiplatform.user"]
    }
  ]

  mlflow_integrations = {
    "central" = {
      central_sa_email               = "sa-mlflow-central@prj-ai-platform-hub.iam.gserviceaccount.com"
      tracking_uri                   = "https://mlflow.platform.agco.internal"
      artifacts_bucket_key           = "artifacts"
      secret_id                      = "mlflow-tracking-uri"
      ml_runner_sa_account_id        = "ml-modeling-sa"
      cluster_accessor_sa_account_id = "sa-shared-gke-accessor"
    }
  }
}
```

---

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| `project_id` | Target GCP project ID for the ML Modeling tenant | `string` | n/a | yes |
| `gke_hub_project_id` | GCP project ID hosting the central GKE cluster (leave empty to skip GKE Workload Identity bindings) | `string` | `""` | no |
| `tenant_namespace` | Kubernetes namespace for tenant workloads (defaults to `workspace-<project_id>`) | `string` | `""` | no |
| `service_accounts` | List of service accounts: `account_id`, optional `create_service_account` (default `true`; set `false` to adopt a Path 1a pre-created SA), `display_name`/`description`, `ksa_name` (defaults to `account_id`), `permissions`, `allow_self_act_as` (defaults to `true` for `ml-modeling-sa`), `github_wif_repositories`, `github_wif_allowed_environments` (optional GitHub Environments for environment-scoped WIF subjects), and `impersonators` | `list(object)` | `[]` | no |
| `wif_project_number` | GCP project number hosting the shared GitHub Actions Workload Identity Pool (required positive numeric string when any SA configures `github_wif_repositories`) | `string` | `""` | no |
| `wif_pool_id` | Workload Identity Pool ID for GitHub Actions OIDC federation | `string` | `"shared-pool"` | no |
| `default_location` | Default GCS location applied when a bucket does not specify a location | `string` | `"US"` | no |
| `labels` | Module-level GCP labels merged onto all provisioned storage buckets and secrets (can be extended or overridden per resource) | `map(string)` | `{}` | no |
| `storage_buckets` | Map of GCS bucket configurations keyed by logical bucket identifier. Defaults to `{}` (no buckets provisioned) | `map(object({...}))` | `{}` | no |
| `mlflow_integrations` | Map of Central MLflow integration configurations keyed by logical integration identifier (`central_sa_email`, `tracking_uri`, optional `artifacts_bucket_key`, `artifacts_bucket_name`, `secret_id`, `ml_runner_sa_account_id`, `cluster_accessor_sa_account_id`, `labels`). Defaults to `{}` | `map(object({...}))` | `{}` | no |
| `voxel_integration` | Optional Voxel 51 / FiftyOne integration configuration (`enabled`, `sa_email`, `raw_images_bucket_key`, `raw_images_bucket_name` for the raw-images GCS bridge; optional nested `mongodb_secret = { mongodb_uri, secret_id, ml_runner_sa_account_id, cluster_accessor_sa_account_id, labels }` for the FiftyOne MongoDB URI secret). Defaults to `{}` (both disabled) | `object({...})` | `{}` | no |

---

## Outputs

| Name | Description |
|------|-------------|
| `project_id` | Target GCP project ID |
| `tenant_namespace` | Resolved Kubernetes namespace |
| `service_accounts` | Map keyed by `account_id` → `{ email, member, id, unique_id, display_name, ksa_name, workload_identity_member }` (`unique_id` is `null` for adopted SAs with `create_service_account = false`) |
| `ml_runner_service_account_email` | Email of the primary ML runner service account (`ml-modeling-sa` or primary MLflow runner SA) when configured, else `null` |
| `workload_identity_members` | Map keyed by `account_id` → Workload Identity principal string |
| `buckets` | Map of provisioned `google_storage_bucket` resources keyed by logical bucket key |
| `bucket_names` | Map of logical bucket keys to provisioned GCS bucket names |
| `bucket_urls` | Map of logical bucket keys to GCS bucket URLs (`gs://<bucket_name>`) |
| `bucket_self_links` | Map of logical bucket keys to GCS bucket self-links |
| `staging_bucket_url` | GCS URL (`gs://<bucket_name>`) of the EU MLOps staging bucket (`eu-mlops-staging` or `staging`) when provisioned, else `null` |
| `mlflow_artifact_roots` | Map of logical MLflow integration keys to GCS artifact root URIs (`gs://<bucket>/`) |
| `mlflow_secret_ids` | Map of logical MLflow integration keys to Secret Manager secret resource IDs (`projects/<project>/secrets/<secret_id>`) |
| `mlflow_artifact_root` | Primary GCS artifact root URI (`gs://<bucket>/`) for MLflow model artifacts when configured, else `null` |
| `mlflow_secret_id` | Resource ID of the primary MLflow tracking URI secret in Secret Manager when provisioned, else `null` |
| `voxel_bridge_configured` | `true` when the cross-project raw images bucket IAM binding for Voxel 51 is active, `false` otherwise |
| `fiftyone_secret_id` | Resource ID of the FiftyOne MongoDB URI secret in Secret Manager (`projects/<project>/secrets/<secret_id>`) when provisioned, else `null` |

---

## Testing

```bash
terraform fmt -check -recursive
terraform init -backend=false
terraform validate
terraform test
```

---

## License

Copyright 2026 Google. This software is provided as-is, without warranty or representation for any use or purpose. Your use of it is subject to your agreement with Google.
