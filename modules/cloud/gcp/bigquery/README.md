# AGCO BigQuery

Creates a BigQuery dataset with its tables, views, materialized views, external tables and
routines.

Built from plain `google_bigquery_*` resources rather than Google's
[`bigquery` module](https://registry.terraform.io/modules/terraform-google-modules/bigquery/google/latest),
because that module still caps the google provider below 8 and roots that also need provider 8
features (for example Vertex AI Memory Bank) could not use it. The resource layout follows
that module's `10.2.1`.
A runnable example is in
[`docs/examples/cloud/gcp/bigquery`](../../../../docs/examples/cloud/gcp/bigquery).

## What it sets

| Area | Setting |
|---|---|
| Location | Regional, default `europe-west3` |
| Access | Dataset access entries, authoritative; default: `projectOwners` as owner |
| Labels | Required; added to every table and view (a table's own labels win) |
| Deletion | Tables protected from deletion by default; dataset contents kept on destroy |
| Encryption | Google-managed by default; a Cloud KMS key through `encryption_key` |
| Time travel, billing | BigQuery defaults unless set |

### Not configurable

- **No public access.** `allUsers` and `allAuthenticatedUsers` are rejected.
- **No data loading.** Loading rows is the application's job, not Terraform's.

## Usage

```hcl
module "reporting" {
  source = "git::https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules.git//modules/cloud/gcp/bigquery?ref=<tag>"

  project_id = "prj-t-example"
  dataset_id = "reporting"
  labels     = { managed-by = "terraform", environment = "tst", owner = "ai-platform" }

  tables = [
    {
      table_id = "orders"
      schema = jsonencode([
        { name = "order_id", type = "STRING", mode = "REQUIRED" },
        { name = "country", type = "STRING", mode = "REQUIRED" },
      ])
    },
  ]
}
```

## Access

`access` replaces the dataset's access list. Each entry sets a `role`
(`roles/bigquery.dataOwner`, `dataEditor`, `dataViewer`, or `OWNER`, `WRITER`, `READER`) and
exactly one of `domain`, `group_by_email`, `user_by_email` or `special_group`. Keep an owner
entry: a list without one leaves the dataset with no owner but the project's IAM.

## Inputs

| Name | Description | Default |
|---|---|---|
| `project_id` | Project of the dataset | required |
| `dataset_id` | Dataset ID (letters, digits, underscores); ForceNew | required |
| `labels` | Dataset labels, also added to tables and views | required |
| `friendly_name` | Display name | `null` |
| `description` | Dataset description | `null` |
| `location` | Region or multi-region; ForceNew | `europe-west3` |
| `resource_tags` | Resource Manager tags | `{}` |
| `access` | Dataset access entries (see above) | `projectOwners` as owner |
| `deletion_protection` | Protect tables and external tables from deletion | `true` |
| `delete_contents_on_destroy` | Delete tables when the dataset is destroyed | `false` |
| `default_table_expiration_ms` | Default table lifetime (min one hour) | `null` |
| `default_partition_expiration_ms` | Default partition lifetime | `null` |
| `max_time_travel_hours` | 48 to 168, multiple of 24 | `null` (168) |
| `storage_billing_model` | `LOGICAL` or `PHYSICAL` | `null` (`LOGICAL`) |
| `encryption_key` | Cloud KMS key for the dataset's tables | `null` |
| `tables` | Tables (schema as JSON) | `[]` |
| `views` | Logical views, standard SQL by default | `[]` |
| `materialized_views` | Materialized views | `[]` |
| `external_tables` | External tables (Cloud Storage, Sheets) | `[]` |
| `routines` | Functions and procedures | `[]` |

## Outputs

| Name | Description |
|---|---|
| `project` | Project of the dataset |
| `dataset_id` | Dataset ID |
| `dataset` | The dataset resource |
| `table_ids` | Table IDs |
| `table_fqns` | `projects/<project>/datasets/<dataset>/tables/<table>` |
| `view_ids` | View IDs |
| `materialized_view_ids` | Materialized view IDs |
| `external_table_ids` | External table IDs |
| `routine_ids` | Routine IDs |

## Provider

`hashicorp/google >= 5.39, < 9`. Tested on 7.x and 8.x.
