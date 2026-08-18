# GCP GKE Cluster

Creates a GKE cluster and any number of node pools. Node pools are entirely
caller-defined: the module ships none and imposes no naming or labelling convention.

Cluster features are exposed as variables and mostly default to GKE's own behaviour, with
three deliberate exceptions that default to enabled: `addons.horizontal_pod_autoscaling`,
`addons.filestore_csi_driver`, and `enable_managed_prometheus`. Managed Prometheus is
billed per sample ingested — set it to `false` if you do not want that.

## What it creates

| Resource | Notes |
|---|---|
| `google_container_cluster.gke_cluster` | One cluster. Regional if `region` is a region, zonal if it is a zone. The default node pool is created and immediately removed. |
| `google_container_node_pool.node_pool` | One per entry in `var.node_pool`. Named `"${gke_cluster_name}-${map key}"`. |

## Usage — minimum

```hcl
module "gke" {
  source = "git::https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules.git//modules/cloud/gcp/gke?ref=<tag>"

  project                 = "my-project"
  region                  = "europe-west3"
  environment             = "dev"
  gke_cluster_name        = "my-cluster"
  network_name            = "projects/host-project/global/networks/my-vpc"
  subnet_name             = "projects/host-project/regions/europe-west3/subnetworks/my-subnet"
  secondary_range_name    = "my-pods-range"
  service_account_email   = "nodes@my-project.iam.gserviceaccount.com"
  enable_private_nodes    = true
  enable_private_endpoint = false

  node_pool = {
    default = {
      node_count = 2
      node_config = {
        machine_type = "e2-standard-4"
        disk_size_gb = 50
      }
    }
  }
}
```

## Usage — a fuller example

Four pools of different shapes: a tainted system pool, an autoscaled application pool,
a stateful pool on SSD, and a scale-to-zero GPU pool.

```hcl
  node_pool = {
    system-pool = {
      node_count     = 2
      node_locations = ["europe-west3-a"]
      node_config = {
        machine_type = "e2-standard-2"
        disk_size_gb = 50
        labels       = { node_role = "system" }
        taints       = [{ key = "system", value = "true", effect = "NO_SCHEDULE" }]
      }
    }

    api-pool = {
      node_count           = 1
      node_locations       = ["europe-west3-a"]
      enable_private_nodes = true
      autoscaling = {
        total_min_node_count = 1
        total_max_node_count = 5
      }
      node_config = {
        machine_type = "e2-standard-16"
        disk_size_gb = 50
        disk_type    = "pd-balanced"
        tags         = ["my-firewall-tag"]
        labels       = { node_role = "api" }
      }
    }

    stateful-pool = {
      node_count     = 3
      node_locations = ["europe-west3-a"]
      node_config = {
        machine_type = "e2-standard-4"
        disk_size_gb = 200
        disk_type    = "pd-ssd"
        labels       = { node_role = "stateful" }
        taints       = [{ key = "stateful", value = "true", effect = "NO_SCHEDULE" }]
      }
    }

    l4-gpu = {
      node_locations = ["europe-west3-b"]
      autoscaling    = { min_node_count = 0, max_node_count = 3, location_policy = "ANY" }
      node_config = {
        machine_type      = "g2-standard-8"
        disk_size_gb      = 100
        disk_type         = "pd-ssd"
        labels            = { workload-type = "gpu" }
        taints            = [{ key = "nvidia.com/gpu", value = "present", effect = "NO_SCHEDULE" }]
        guest_accelerator = { type = "nvidia-l4", count = 1 }
      }
    }
  }
```

---

# Node pool reference — `var.node_pool`

`map(object({...}))`. **Required, no default.** The map key becomes the pool's name suffix.

> **The map key is load-bearing.** The pool is named `"${gke_cluster_name}-${key}"`, and GKE
> cannot rename a node pool in place. Changing a key destroys and recreates that pool.

## Pool-level fields

| Field | Type | Default | Values and impact |
|---|---|---|---|
| `node_count` | number | `null` | Fixed node count **per zone** in `node_locations`. Omit when using `autoscaling`. Updatable in place. |
| `node_locations` | list(string) | `null` | Zones the pool runs in, e.g. `["europe-west3-a","europe-west3-b"]`. Omitted → the cluster's own zones. **A single zone means no zonal redundancy for this pool**, and for GPU pools it means a stockout in that zone blocks all scale-up. |
| `enable_private_nodes` | bool | `null` | Emits a `network_config` block. Omitted → inherits the cluster's `private_cluster_config`. Usually leave unset. |
| `autoscaling` | object | `null` | Omitted → fixed-size pool, no autoscaler. See below. |
| `management` | object | `{}` | `auto_repair`, `auto_upgrade`, both default `true`. **`auto_upgrade = true` lets GKE drain nodes at any time unless `maintenance_policy` is set.** For pools running stateful workloads, pair with a PodDisruptionBudget. |
| `upgrade_settings` | object | `{}` | `max_surge` (default `1`), `max_unavailable` (default `0`). Surge upgrades add a node before draining one. |
| `node_config` | object | required | See below. `machine_type` is the only required field. |

## `autoscaling`

Two mutually exclusive counting styles — **do not mix them**, GKE rejects it at apply time.

| Field | Meaning |
|---|---|
| `min_node_count` / `max_node_count` | **Per zone.** With three zones, `max_node_count = 3` allows 9 nodes. |
| `total_min_node_count` / `total_max_node_count` | **Cluster-wide** across all the pool's zones. Prefer these for multi-zone pools. |
| `location_policy` | `BALANCED` (spread evenly) or `ANY` (use whichever zone has capacity). `ANY` is right for GPU or spot pools where capacity is scarce; it does nothing on a single-zone pool. |

`min_node_count = 0` lets a pool scale to zero — useful for expensive GPU pools.

## `node_config`

> ⚠️ **Most `node_config` fields force the node pool to be recreated.** `machine_type`,
> `disk_size_gb`, `disk_type`, `image_type`, `taints`, `guest_accelerator`, `tags`, and
> `oauth_scopes` all replace the pool. Only `labels`, `node_count`, `autoscaling`,
> `management`, and `node_locations` update in place. Plan before changing anything here on
> a live pool.

| Field | Type | Default | Values and impact |
|---|---|---|---|
| `machine_type` | string | **required** | Any GCE machine type. **Must match the accelerator family:** NVIDIA L4 requires `g2-*`, T4 requires `n1-*`. A mismatch fails at apply. |
| `disk_size_gb` | number | `null` | Boot disk size. Omitted → GKE's default (100 GB). Small disks slow image pulls on scale-up. |
| `disk_type` | string | `null` | `pd-standard`, `pd-balanced`, `pd-ssd`, or a hyperdisk type. Omitted → GKE's default (currently `pd-balanced`). `pd-standard` is HDD-class and noticeably slower for image pulls and I/O-heavy workloads. |
| `image_type` | string | `null` | `COS_CONTAINERD` (GKE default), `UBUNTU_CONTAINERD`, or a Windows variant. COS is required for GKE-managed GPU drivers. |
| `spot` | bool | `null` | `true` uses Spot VMs — much cheaper, **preemptible at any time**. Never use for stateful workloads. Prefer this over the legacy `preemptible` field, which this module does not expose. |
| `labels` | map(string) | `{}` | Kubernetes node labels, merged with `{ env = var.environment }` which the module always applies. This is what workloads select on via `nodeSelector`. **Updatable in place.** |
| `tags` | list(string) | `[]` | GCE **network** tags, used by VPC firewall rules. Not Kubernetes labels, not GCP resource labels. |
| `metadata` | map(string) | `null` | GCE instance metadata. Omitted → GKE manages the map alone. If you set it, you must include `disable-legacy-endpoints = "true"` yourself, or GKE's own entry will be overwritten. |
| `service_account` | string | `null` | Per-pool override. Omitted → `var.service_account_email`. Use a dedicated SA, never the Compute Engine default. |
| `oauth_scopes` | list(string) | `["https://www.googleapis.com/auth/cloud-platform"]` | Scope breadth is intentional; least privilege is enforced through IAM on the node service account, not through scopes. |
| `taints` | list(object) | `[]` | Repels pods that lack a matching toleration. Empty list → no taint block. See below. |
| `guest_accelerator` | object | `null` | GPUs. Omitted → no accelerator. See below. |
| `workload_metadata_mode` | string | `"GKE_METADATA"` | `GKE_METADATA` enables Workload Identity for pods on this pool. `GCE_METADATA` exposes the legacy metadata server — only for workloads that need the node's own SA token. |
| `enable_secure_boot` | bool | `true` | Shielded VM secure boot. Leave on. |
| `enable_integrity_monitoring` | bool | `true` | Shielded VM integrity monitoring. Leave on. |

### `taints`

A list, so a pool can have none, one, or several.

| Field | Values |
|---|---|
| `key` / `value` | Free-form. Must match the workload's toleration exactly. |
| `effect` | `NO_SCHEDULE` (pods without a toleration never land here), `PREFER_NO_SCHEDULE` (soft), `NO_EXECUTE` (also evicts already-running pods). |

**A taint with no matching toleration leaves pods Pending forever.** A taint is also not a
placement guarantee in the other direction: tolerating a taint does not attract a pod to that
pool. Pair the taint with a `labels` entry the workload selects on, or the pod may land
somewhere else entirely.

### `guest_accelerator`

| Field | Type | Default | Notes |
|---|---|---|---|
| `type` | string | required | e.g. `nvidia-l4`, `nvidia-tesla-t4`, `nvidia-tesla-a100`, `nvidia-h100-80gb`. **GPU availability is zone-specific** — verify with `gcloud compute accelerator-types list --filter="zone:<zone>"` before choosing `node_locations`, or pool creation fails. |
| `count` | number | required | GPUs per node. Some machine types have a fixed count (`g2-standard-8` ships exactly one L4). |
| `gpu_driver_version` | string | `"LATEST"` | `LATEST`, `DEFAULT`, or `INSTALLATION_DISABLED` if you install drivers yourself. |

GPU pods must **request** the GPU (`resources.limits."nvidia.com/gpu"`) or carry a
`nodeSelector` for a label unique to the GPU pool. Tolerating the taint alone can let a pod
schedule onto a non-GPU node and fail at CUDA initialisation — a silent failure rather than a
Pending pod.

---

# Cluster reference

## Required

| Variable | Type | Impact |
|---|---|---|
| `project` | string | GCP project ID. Also derives the Workload Identity pool, `"${project}.svc.id.goog"`. |
| `region` | string | Passed to the cluster's `location`. **A region gives a regional cluster** (3-zone control plane); a zone string like `us-central1-a` gives a cheaper zonal cluster with a single control plane. |
| `environment` | string | Applied as the `env` node label on every pool. |
| `gke_cluster_name` | string | Cluster name and the prefix of every node pool name. |
| `network_name` | string | VPC self link. Force-new. |
| `subnet_name` | string | Subnet self link. Force-new. |
| `secondary_range_name` | string | Name of the subnet secondary range for **Pods**. Force-new. |
| `service_account_email` | string | Default node service account. |
| `enable_private_nodes` | bool | `true` gives nodes internal IPs only — they need Cloud NAT for egress. |
| `enable_private_endpoint` | bool | `true` makes the control-plane endpoint reachable only from inside the VPC. `false` exposes it publicly; **combine with `master_authorized_networks` or it accepts connections from any IP.** |

## Optional — networking and access

| Variable | Type | Default | Values and impact |
|---|---|---|---|
| `services_secondary_range_name` | string | `null` | Subnet secondary range for **Services**. `null` lets GKE manage the range (it may use a Google-managed range that does not consume your subnet). Set it when your platform team pre-creates ranges on a Shared VPC. Force-new. |
| `master_authorized_networks` | list(object) | `[]` | `cidr_block` + optional `display_name`. **Empty list emits no block, meaning the control plane accepts connections from anywhere** (subject to IAM). Populating it is the single biggest security improvement available here — but any CI runner not on the list loses cluster access, which matters if your pipeline manages Kubernetes or Helm resources. |
| `gcp_public_cidrs_access_enabled` | bool | `null` | Only read when the list above is non-empty. `false` also blocks Google's public ranges. |
| `network_policy_enabled` | bool | `false` | Enables NetworkPolicy enforcement. **Requires `addons.network_policy = true` as well — setting only one does nothing.** Turning it on rolls every node pool. Safe to enable before writing policies: with no NetworkPolicy objects, all traffic is still allowed. |
| `network_policy_provider` | string | `"CALICO"` | Only read when the above is `true`. |
| `datapath_provider` | string | `null` | `ADVANCED_DATAPATH` selects Dataplane V2, which has NetworkPolicy built in — do **not** also set `network_policy_enabled`. `LEGACY_DATAPATH` for the older datapath. ⚠️ **Force-new: changing this on an existing cluster destroys and recreates it.** Only choose this at creation time. |

## Optional — operations

| Variable | Type | Default | Values and impact |
|---|---|---|---|
| `release_channel` | string | `null` | `RAPID`, `REGULAR`, or `STABLE`. Controls how quickly GKE versions land on you. `null` omits the block and leaves the cluster's existing channel alone — note a cluster is always in *some* channel, so setting this on an existing cluster may enrol or move it. |
| `maintenance_policy` | object | `null` | `null` means **GKE may run automatic maintenance at any hour**. Set `daily_maintenance_window = { start_time = "02:00" }` (UTC, `HH:MM`) or `recurring_window = { start_time, end_time, recurrence }` with RFC3339 timestamps and an RFC5545 `RRULE`. Set only one. Strongly recommended when any pool has `auto_upgrade = true` and runs stateful workloads. |
| `cluster_autoscaling` | object | `{}` | Node auto-provisioning, which lets GKE create *new* pools on demand — distinct from per-pool autoscaling. `enable` (default `false`), `autoscaling_profile` (`BALANCED` or `OPTIMIZE_UTILIZATION`), and `resource_limits`, a list of `{ resource_type, minimum, maximum }` where `resource_type` is `"cpu"`, `"memory"`, or a GPU type. Empty list emits no limits. |
| `addons` | object | `{}` | `horizontal_pod_autoscaling` (default `true`), `filestore_csi_driver` (default `true`), `network_policy` (default `false`). All in **positive** sense — the module inverts them where GKE's field is `disabled`. `filestore_csi_driver` must be `true` for Filestore-backed `ReadWriteMany` volumes. |
| `logging_component_config` | list(string) | `["SYSTEM_COMPONENTS","WORKLOADS"]` | Add `APISERVER`, `CONTROLLER_MANAGER`, `SCHEDULER` for control-plane audit logs. `WORKLOADS` means container stdout/stderr, which is the bulk of the log cost. |
| `monitoring_component_config` | list(string) | `["SYSTEM_COMPONENTS"]` | Optional extras include `APISERVER`, `SCHEDULER`, `CONTROLLER_MANAGER`, `POD`, `HPA`, `KUBELET`, `CADVISOR`. |
| `enable_managed_prometheus` | bool | `true` | Google Cloud Managed Service for Prometheus. |
| `resource_labels` | map(string) | `{}` | **GCP resource labels on the cluster** — for billing and inventory. Not Kubernetes labels, not network tags. |
| `deletion_protection` | bool | `true` | Terraform-side guard: `terraform destroy` fails while `true`. GKE has no equivalent API field, so this exists only in state. Set `false` before intentionally destroying a cluster. |

---

## Deliberate omissions

These are **not** oversights. Each is a few lines to add when a consumer needs it — open a PR
rather than working around the module.

**Workload Identity is always on.** There is no toggle, because the only correct value is
enabled — it is what lets pods reach GCP APIs without service account keys. If a specific
workload needs the legacy metadata server, set `workload_metadata_mode = "GCE_METADATA"` on
that one pool instead of weakening the whole cluster.

**`remove_default_node_pool` and `initial_node_count` are hardcoded.** This module manages its
own pools; exposing these would let a caller accidentally keep an unmanaged default pool.

**Cluster features not exposed:** `binary_authorization`, `database_encryption` (etcd CMEK),
`authenticator_groups_config` (RBAC via Google Groups), `dns_config`, `gateway_api_config`,
`vertical_pod_autoscaling`, `cost_management_config`, `enable_intranode_visibility`, and
`master_ipv4_cidr_block`. The last one is deferred deliberately: it is force-new, so an
incorrect value proposes destroying the cluster.

**Node pool fields not exposed:** `boot_disk_kms_key`, `sandbox_config`, `placement_policy`,
`linux_node_config`, `kubelet_config`, `local_ssd_count`, `max_pods_per_node`, and the legacy
`preemptible` (superseded by `spot`).

## Migrating from an older version of this module

Earlier revisions declared four separate node pool resources (`system_pool`,
`api_node_pool`, `stateful_pool`, `gpu_pool`). They are now one `for_each` resource, so the
resource addresses changed. Add `moved` blocks in the root module:

```hcl
moved {
  from = module.gke.google_container_node_pool.system_pool
  to   = module.gke.google_container_node_pool.node_pool["system-pool"]
}
```

Keep the map keys identical to the old pool name suffixes (`system-pool`, not `system`), or
the generated pool name changes and GKE recreates the pool instead of adopting it.

## Testing

```bash
terraform -chdir=modules/cloud/gcp/gke init -backend=false
terraform -chdir=modules/cloud/gcp/gke test
```

`tests/basic.tftest.hcl` uses `mock_provider`, so it needs no GCP credentials. The assertions
cover the behaviour that regresses silently: that omitted optional blocks emit nothing at all,
that supplied ones land with the right values, and that the `addons` polarity is not inverted.

<!-- BEGIN_TF_DOCS -->
<!-- terraform-docs output is injected here. Run `make docs`. -->
<!-- END_TF_DOCS -->
