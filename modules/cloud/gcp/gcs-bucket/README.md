# AGCO GCS Bucket

Creates a Cloud Storage bucket on Google's
[`cloud-storage` simple_bucket module](https://registry.terraform.io/modules/terraform-google-modules/cloud-storage/google/latest/submodules/simple_bucket)
(pinned to `12.4.1`).

The bucket resource comes from Google. The interface, a small fixed baseline and the IAM bindings
are this module's own. A runnable example is in
[`docs/examples/cloud/gcp/gcs-bucket`](../../../../docs/examples/cloud/gcp/gcs-bucket).

## What it sets

| Area | Setting |
|---|---|
| Location | Regional, default `europe-west3` |
| Access | Uniform bucket-level access, public access prevention `enforced` |
| Storage class | `STANDARD` by default |
| Versioning | Off by default |
| Soft delete | Off by default (`0` days) |
| Lifecycle | Caller's rules, passed through |
| IAM | Bindings keyed by role and member; Kubernetes service accounts through Workload Identity Federation for GKE |

### Not configurable

Uniform bucket-level access and public access prevention are always on, and IAM is never passed to
the Google module. Its `iam_members` are keyed by list position, so adding a grant at the front
destroys and recreates every binding after it, which briefly removes access. This module creates
the bindings itself, keyed by role and member.

## Usage

```hcl
module "loki_chunks" {
  source = "git::https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules.git//modules/cloud/gcp/gcs-bucket?ref=<tag>"

  project_id = "prj-t-ai-plt-mgmt-asig"
  name       = "agco-dt-aiplt-mgmt-tst-loki-chunks"
  labels     = { managed-by = "terragrunt", environment = "tst", owner = "ai-platform" }

  lifecycle_rules = [
    { action = { type = "Delete" }, condition = { age = 97 } },
    { action = { type = "AbortIncompleteMultipartUpload" }, condition = { age = 7 } },
  ]

  workload_identity_access = [
    { namespace = "monitoring", service_account = "loki", role = "roles/storage.objectAdmin" },
  ]
}
```

## Inputs

| Name | Default | Notes |
|---|---|---|
| `project_id` | – | |
| `name` | – | Globally unique, 3–63 lowercase characters. ForceNew |
| `location` | `europe-west3` | ForceNew |
| `storage_class` | `STANDARD` | `STANDARD`, `NEARLINE`, `COLDLINE` or `ARCHIVE` |
| `labels` | – (required, non-empty) | |
| `force_destroy` | `false` | |
| `versioning_enabled` | `false` | Pair with a lifecycle rule that deletes noncurrent versions |
| `soft_delete_retention_days` | `0` | `0` (off) or 7–90. Days; the module converts to seconds |
| `retention_policy` | `null` | `retention_period_days`, `is_locked` (default `false`). A locked policy can never be removed or shortened |
| `lifecycle_rules` | `[]` | Same shape as the Google module. `action.type` is `Delete`, `SetStorageClass` (needs `storage_class`) or `AbortIncompleteMultipartUpload` |
| `iam_members` | `[]` | `role`, `member`. `allUsers` and `allAuthenticatedUsers` are rejected |
| `workload_identity_access` | `[]` | `namespace`, `service_account`, `role`, `cluster_project_id` (default `project_id`) |

### `workload_identity_access`

Grants a role to a Kubernetes service account directly, as the principal
`principal://iam.googleapis.com/projects/<number>/locations/global/workloadIdentityPools/<cluster_project_id>.svc.id.goog/subject/ns/<namespace>/sa/<service_account>`.
No Google service account and no `iam.gke.io/gcp-service-account` annotation are needed. The
cluster must have Workload Identity on. The module reads the cluster project's number, so the
deployer needs `resourcemanager.projects.get` there (included in `roles/storage.admin`).

## Outputs

| Name | Notes |
|---|---|
| `name` | |
| `url` | `gs://<name>` |
| `self_link` | |
| `workload_identity_members` | Role and principal of each Workload Identity binding |

## Changes that recreate the bucket

`name` and `location` are ForceNew: the bucket and every object in it are destroyed (only when
`force_destroy` is `true`; otherwise the apply fails while objects remain).
