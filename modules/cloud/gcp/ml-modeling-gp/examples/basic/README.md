> Copyright 2026 Google. This software is provided as-is, without warranty or representation for any use or purpose. Your use of it is subject to your agreement with Google.

# Basic ML Modeling Tenant Module Example

This example demonstrates how to deploy the `ml-modeling-gp` module via `.tfvars` to provision Google Service Accounts (`sa-cluster-accessor`, `ml-modeling-sa`), configure optional Workload Identity bindings for the central shared GKE cluster, provision parameterized multi-bucket Cloud Storage (`raw-images`, `artifacts`, `telemetry`) with retention policies, lifecycle rules, and FinOps labels, configure Central MLflow server integrations, and optionally enable the Voxel 51 cross-project raw-images GCS bucket IAM bridge.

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
| `service_accounts` | List of service accounts, KSA names, and IAM permissions | `list(object)` | `[]` | no |
| `default_location` | Default GCS location applied when a bucket does not specify a location | `string` | `"US"` | no |
| `labels` | Module-level GCP labels merged onto all provisioned storage buckets | `map(string)` | `{}` | no |
| `storage_buckets` | Map of GCS bucket configurations keyed by logical bucket identifier | `map(object)` | `{}` | no |
| `mlflow_integrations` | Map of Central MLflow integration configurations keyed by logical integration identifier | `map(object)` | `{}` | no |
| `voxel_integration` | Optional Voxel 51 cross-project raw-images GCS bucket IAM bridge configuration (`enabled`, `sa_email`, `raw_images_bucket_key`, `raw_images_bucket_name`) | `object` | `{}` | no |

## Outputs

| Name | Description |
|------|-------------|
| `project_id` | Target GCP project ID |
| `tenant_namespace` | Resolved Kubernetes namespace used for Workload Identity bindings |
| `service_accounts` | Map of created service accounts (`email`, `member`, `id`, `unique_id`, `ksa_name`, `workload_identity_member`), keyed by `account_id` |
| `workload_identity_members` | Map of Workload Identity member principal strings, keyed by `account_id` |
| `buckets` | Map of provisioned `google_storage_bucket` resources keyed by logical bucket key |
| `bucket_names` | Map of logical bucket keys to provisioned GCS bucket names |
| `bucket_urls` | Map of logical bucket keys to GCS bucket URLs (`gs://<bucket_name>`) |
| `bucket_self_links` | Map of logical bucket keys to GCS bucket self-links |
| `mlflow_artifact_roots` | Map of logical MLflow integration keys to GCS artifact root URIs (`gs://<bucket>/`) |
| `mlflow_secret_ids` | Map of logical MLflow integration keys to Secret Manager secret resource IDs (`projects/<project>/secrets/<secret_id>`) |
| `mlflow_artifact_root` | Primary GCS artifact root URI (`gs://<bucket>/`) for MLflow model artifacts when configured, else `null` |
| `mlflow_secret_id` | Resource ID of the primary MLflow tracking URI secret in Secret Manager when provisioned, else `null` |
| `voxel_bridge_configured` | `true` when the cross-project raw images bucket IAM binding for Voxel 51 is active, `false` otherwise |

---

## License & Support

Copyright 2026 Google. This software is provided as-is, without warranty or representation for any use or purpose. Your use of it is subject to your agreement with Google.
