> Copyright 2026 Google. This software is provided as-is, without warranty or representation for any use or purpose. Your use of it is subject to your agreement with Google.

# Basic ML Modeling Tenant Module Example

This example demonstrates how to deploy the `ml-modeling-gp` module via `.tfvars` to provision or adopt Google Service Accounts (`sa-cluster-accessor`, `ml-modeling-sa`) with optional self-`actAs`, GitHub Actions OIDC Workload Identity Federation (`wif_project_number`, `wif_pool_id`, environment-scoped `github_wif_allowed_environments`), and developer `impersonators`, configure optional Workload Identity bindings for the central shared GKE cluster, provision parameterized multi-bucket Cloud Storage (`raw-images`, `artifacts`, `telemetry`, and optional `eu-mlops-staging` / `staging`) with retention policies, lifecycle rules, and FinOps labels, configure Central MLflow server integrations, and optionally enable the Voxel 51 / FiftyOne integration (raw-images GCS bucket IAM bridge and/or `mongodb_secret` Secret Manager provisioning).

## Requirements

- **Terraform**: `>= 1.9.0`
- **Google Cloud Provider**: `>= 5.0.0, < 7.0.0`

## Usage

1. Initialize Terraform:
   ```bash
   terraform init
   ```

2. Plan deployment:
   ```bash
   terraform plan -var-file="terraform.tfvars"
   ```

3. Apply configuration:
   ```bash
   terraform apply -var-file="terraform.tfvars"
   ```

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| `project_id` | Target GCP Project ID for the example | `string` | `"prj-t-demo-goldenpath-osxq"` | no |
| `region` | Target GCP Region for tenant resources | `string` | `"us-east4"` | no |
| `gke_hub_project_id` | Hub GCP Project ID for shared GKE cluster (leave empty to skip GKE Workload Identity bindings) | `string` | `""` | no |
| `service_accounts` | List of service accounts (`account_id`, optional `display_name`, `description`, `ksa_name`, `permissions`, `create_service_account`, `allow_self_act_as`, `github_wif_repositories`, `github_wif_allowed_environments`, `impersonators`) | `list(object)` | `[]` | no |
| `wif_project_number` | GCP project number hosting the shared GitHub Actions Workload Identity Pool (required when any SA sets `github_wif_repositories`) | `string` | `""` | no |
| `wif_pool_id` | Workload Identity Pool ID used for GitHub Actions OIDC WIF bindings | `string` | `"shared-pool"` | no |
| `default_location` | Default GCS location applied when a bucket does not specify a location | `string` | `"US"` | no |
| `labels` | Module-level GCP labels merged onto all provisioned storage buckets and secrets | `map(string)` | `{}` | no |
| `storage_buckets` | Map of GCS bucket configurations keyed by logical bucket identifier | `map(object)` | `{}` | no |
| `mlflow_integrations` | Map of Central MLflow integration configurations keyed by logical integration identifier | `map(object)` | `{}` | no |
| `voxel_integration` | Optional Voxel 51 / FiftyOne integration configuration (`enabled`, `sa_email`, `raw_images_bucket_key`, `raw_images_bucket_name` for the raw-images GCS bridge; optional nested `mongodb_secret` with `mongodb_uri`, `secret_id`, `ml_runner_sa_account_id`, `cluster_accessor_sa_account_id`, `labels`) | `object` | `{}` | no |

## Outputs

| Name | Description |
|------|-------------|
| `project_id` | Target GCP project ID |
| `tenant_namespace` | Resolved Kubernetes namespace used for Workload Identity bindings |
| `service_accounts` | Map of created and adopted service accounts (`email`, `member`, `id`, `unique_id`, `display_name`, `ksa_name`, `workload_identity_member`), keyed by `account_id` (`unique_id` is `null` for adopted SAs) |
| `ml_runner_service_account_email` | Email of the primary ML runner service account (`ml-modeling-sa` or primary MLflow runner SA) when configured, else `null` |
| `workload_identity_members` | Map of Workload Identity member principal strings, keyed by `account_id` |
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

## License & Support

Copyright 2026 Google. This software is provided as-is, without warranty or representation for any use or purpose. Your use of it is subject to your agreement with Google.
