# GCP Filestore

Creates a single Filestore instance with one file share. Typically used to back a
`ReadWriteMany` PersistentVolume in GKE via the Filestore CSI driver.

## What it creates

| Resource | Notes |
|---|---|
| `google_filestore_instance.filestore` | One instance, one `file_shares` block, one `networks` block fixed to `MODE_IPV4`. |

## Usage

```hcl
module "filestore" {
  source = "git::https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules.git//modules/cloud/gcp/filestore?ref=<tag>"

  project                = "my-project"
  region                 = "europe-west3"
  zone                   = "a"
  filestore_name         = "shared-plugins"
  filestore_network_name  = "projects/host-project/global/networks/my-vpc"
  filestore_tier         = "BASIC_HDD"
  filestore_capacity_gb  = 1024
  filestore_share_name   = "shared"
  filestore_network_mode = "PRIVATE_SERVICE_ACCESS"
}
```

## Inputs

### Required

| Variable | Type | Impact |
|---|---|---|
| `project` | string | GCP project ID. |
| `region` | string | Combined with `zone` to form the instance `location`. |
| `filestore_name` | string | Instance name. Force-new. |
| `filestore_network_name` | string | VPC self link or `projects/<host>/global/networks/<vpc>`. On a Shared VPC this is the host project's network. Force-new. |

### Optional

| Variable | Type | Default | Values and impact |
|---|---|---|---|
| `zone` | string | `"a"` | ⚠️ **A single letter, not a full zone.** `location` is built as `"${region}-${zone}"`, so passing `"europe-west3-a"` produces `"europe-west3-europe-west3-a"` and the apply fails. |
| `filestore_tier` | string | `"STANDARD"` | `BASIC_HDD`, `BASIC_SSD`, `ZONAL`, `REGIONAL`, `ENTERPRISE`. `STANDARD` and `PREMIUM` are legacy aliases for `BASIC_HDD` and `BASIC_SSD`. Tier sets the **performance floor and the minimum capacity** — `BASIC_HDD` is throughput-limited and a poor fit for media- or image-heavy read patterns; `BASIC_SSD` or `ZONAL` cost more and are considerably faster. Force-new. |
| `filestore_capacity_gb` | number | `1024` | Share size in GB. Each tier has its own minimum (1024 for `BASIC_HDD`, 2560 for `BASIC_SSD`). Capacity can be increased in place but never decreased. On the basic tiers, **throughput scales with capacity** — a larger share is faster. |
| `filestore_share_name` | string | `"shared"` | NFS share name. Appears in the CSI `volume_handle` as `modeInstance/<location>/<instance>/<share>`, so **changing it breaks any existing PersistentVolume** that references it. Force-new. |
| `filestore_network_mode` | string | `"PRIVATE_SERVICE_ACCESS"` | `DIRECT_PEERING`, `PRIVATE_SERVICE_ACCESS`, or `PRIVATE_SERVICE_CONNECT`. See the warning below. Force-new. |

## ⚠️ Tier and network mode must be compatible

The defaults — `STANDARD` (= `BASIC_HDD`) with `PRIVATE_SERVICE_ACCESS` — are a valid pairing.
Not every combination is.

`PRIVATE_SERVICE_CONNECT` is the one to watch: with a basic tier it passes `terraform validate`
and then **fails at the API**. PSC requires a modern tier and a service-connection policy or a
`reserved_ip_range`, which this module does not expose.

Set both explicitly rather than relying on the defaults. Known-good pairings:

| Tier | Network mode |
|---|---|
| `BASIC_HDD`, `BASIC_SSD` | `PRIVATE_SERVICE_ACCESS` or `DIRECT_PEERING` |
| `ZONAL`, `REGIONAL`, `ENTERPRISE` | `PRIVATE_SERVICE_ACCESS`, or `PRIVATE_SERVICE_CONNECT` with a reserved range configured outside this module |

`PRIVATE_SERVICE_ACCESS` requires a private services access connection on the VPC, which on a
Shared VPC is the host project's responsibility and must exist before the apply.

## Outputs

| Output | Use |
|---|---|
| `filestore_ip_address` | The NFS server IP. Mount target for a PersistentVolume. |
| `filestore_share_name` | Share name. |
| `filestore_location` | The composed `region-zone`. |
| `filestore_instance_name` | Instance name. |

All four are needed to build a static PersistentVolume for the Filestore CSI driver, whose
`volume_handle` is `modeInstance/<filestore_location>/<filestore_instance_name>/<filestore_share_name>`.

## Notes

**The instance is zonal on the basic tiers.** A share in `europe-west3-a` served to pods in
`europe-west3-b` adds cross-zone latency and egress. Keep the share in the same zone as the
node pools that mount it, or use the `REGIONAL`/`ENTERPRISE` tiers — though note this module
composes `location` as `region-zone`, so it cannot currently express a region-scoped location
those tiers require.

**Consuming it from GKE** requires the Filestore CSI driver addon on the cluster. The
`gke` module in this repo enables it by default via `addons.filestore_csi_driver`.

**Not exposed:** `deletion_protection_enabled`, `labels`, `kms_key_name` (CMEK), backup
schedules, `reserved_ip_range`, and multiple file shares per instance. Open a PR if you need
one — nothing here is a deliberate architectural stance, they simply have no consumer yet.

## Testing

```bash
terraform -chdir=modules/cloud/gcp/filestore init -backend=false
terraform -chdir=modules/cloud/gcp/filestore test
```

`tests/basic.tftest.hcl` uses `mock_provider`, so no GCP credentials are needed. It pins the
`region`-plus-zone-letter contract and checks that caller overrides reach the resource.

<!-- BEGIN_TF_DOCS -->
<!-- terraform-docs output is injected here. Run `make docs`. -->
<!-- END_TF_DOCS -->
