# AGCO GKE Cluster

Creates an AGCO GKE cluster on Google's
[`kubernetes-engine` private-cluster module](https://registry.terraform.io/modules/terraform-google-modules/kubernetes-engine/google/latest/submodules/private-cluster)
(pinned to `45.0.0`).

Most settings are inputs; a small security and bootstrap baseline is fixed (see
[Not configurable](#not-configurable)). The defaults reproduce the current test management
cluster (`agco-dt-aiplatform-tst-gke`), but callers should pass the values explicitly (from
Terragrunt) so the deployed configuration can be read from the caller.

A runnable example is in [`docs/examples/cloud/gcp/gke-cluster`](../../../../docs/examples/cloud/gcp/gke-cluster).

## What it sets

| Area | Setting |
|---|---|
| Location | Regional cluster (default `europe-west3`) |
| Network | Shared VPC: host project, network, subnet, named Pod and Service ranges |
| Control plane | Private nodes. Authorized networks always enabled with no ranges by default, so the public IP endpoint accepts no external traffic. The DNS endpoint is open to external traffic and every request is authorised by IAM (`container.clusters.connect`): CI and kubectl connect through it. No dedicated `/28` (`master_ipv4_cidr_block` unset): the private endpoint comes from the node subnet, as on the current cluster |
| Versions | `REGULAR` release channel, no pinned version |
| Maintenance | Sunday 02:00–06:00 UTC |
| Identity | Workload Identity on; nodes use the given service account; the module never creates one |
| Add-ons | HPA, HTTP load balancing, PD CSI, DNS cache on; Filestore CSI off |
| Network policy | Calico, on by default |
| Security | Shielded nodes, `GKE_METADATA`, kubelet read-only port off, security posture `BASIC`, vulnerability scanning off |
| Observability | Logging: system + workloads. Monitoring: system. Managed Prometheus on |
| Node pools | Default pool removed. Each pool autoscales on cluster-wide totals, `BALANCED`, 100 GB `pd-balanced`, `COS_CONTAINERD`, secure boot, auto-repair and auto-upgrade, surge 1 / unavailable 0. Every node gets an `env` label |

### Not configurable

The default node pool is always removed, the module never creates a service account, and
shielded nodes, the `GKE_METADATA` metadata server and a closed kubelet read-only port are always
on.

## Usage

```hcl
module "gke_cluster" {
  source = "git::https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules.git//modules/cloud/gcp/gke-cluster?ref=<tag>"

  project_id            = "prj-t-ai-plt-mgmt-asig"
  environment           = "tst"
  cluster_name          = "agco-dt-aiplt-mgmt-tst-gke"
  resource_labels       = { managed-by = "terragrunt", environment = "tst" }
  service_account_email = "project-service-account@prj-t-ai-plt-mgmt-asig.iam.gserviceaccount.com"

  network_project_id  = "prj-t-svpc-s8xm"
  network_name        = "agco-t-nw-host-01-vpc-01"
  subnetwork_name     = "agco-t-eu-west3-sb-01"
  pods_range_name     = "agco-t-eu-west3-sb-01-secondary-03"
  services_range_name = "agco-t-eu-west3-sb-01-secondary-02"

  node_pools = {
    platform-pool = {
      machine_type   = "e2-standard-4"
      node_locations = ["europe-west3-a", "europe-west3-b"]
      min_count      = 4
      max_count      = 6
      labels         = { node_role = "platform" }
    }
  }
}
```

## Inputs

| Name | Default | Notes |
|---|---|---|
| `project_id` | – | |
| `region` | `europe-west3` | |
| `environment` | – | Added to every node as the `env` label |
| `cluster_name` | – | ForceNew |
| `network_project_id`, `network_name`, `subnetwork_name` | – | Names, not self-links. ForceNew |
| `pods_range_name`, `services_range_name` | – | Secondary range names on the subnet. ForceNew |
| `service_account_email` | – | Node service account |
| `enable_private_nodes` | `true` | ForceNew |
| `enable_private_endpoint` | `false` | `true` turns off the public IP endpoint. CI and kubectl use the DNS endpoint, so they are unaffected. The DNS endpoint stays reachable from outside unless `dns_allow_external_traffic` is `false` |
| `master_authorized_networks` | `[]` | IP ranges allowed to reach the IP endpoints. Empty means none from outside the VPC |
| `gcp_public_cidrs_access_enabled` | `false` | Also allow all Google Cloud public IPs. Does not cover GitHub-hosted runners |
| `dns_allow_external_traffic` | `true` | DNS endpoint reachable from outside the VPC, IAM-authorised |
| `release_channel` | `REGULAR` | `RAPID`, `REGULAR` or `STABLE` |
| `maintenance_window` | Sunday 02:00–06:00 UTC | `start_time`, `end_time`, `recurrence` |
| `deletion_protection` | `true` | |
| `addons` | HPA, HTTP LB, PD CSI, DNS cache on; Filestore CSI, GCS FUSE CSI off | `horizontal_pod_autoscaling`, `http_load_balancing`, `gce_pd_csi_driver`, `filestore_csi_driver`, `dns_cache`, `gcs_fuse_csi_driver` (mount Cloud Storage buckets as volumes) |
| `network_policy_enabled` | `true` | Changing it on a running cluster recreates every node |
| `network_policy_provider` | `CALICO` | |
| `gateway_api_channel` | `null` (off) | `CHANNEL_STANDARD` or `CHANNEL_DISABLED`. GKE installs and manages the Gateway API CRDs; no chart may install its own |
| `security_posture` | `BASIC` / `VULNERABILITY_DISABLED` | `mode`, `vulnerability_mode` |
| `enable_managed_prometheus` | `true` | Billed per sample |
| `logging_enabled_components` | `["SYSTEM_COMPONENTS", "WORKLOADS"]` | |
| `monitoring_enabled_components` | `["SYSTEM_COMPONENTS"]` | |
| `resource_labels` | – (required, non-empty) | Cluster labels |
| `node_pools` | – | Map keyed by pool name. See below |

### `node_pools`

| Field | Default |
|---|---|
| `machine_type` | – |
| `min_count`, `max_count` | – (cluster-wide totals) |
| `node_locations` | `[]` (cluster zones) |
| `location_policy` | `BALANCED` |
| `disk_size_gb` | `100` |
| `disk_type` | `pd-balanced` |
| `image_type` | `COS_CONTAINERD` |
| `spot` | `false` |
| `initial_node_count` | `ceil(min_count / zones)` per zone, or `1` with no `node_locations` | At creation only; GKE ignores later changes |
| `auto_repair` | `true` |
| `auto_upgrade` | `true` (must be `true`: the cluster is always in a release channel, where GKE requires it) |
| `max_surge`, `max_unavailable` | `1`, `0` |
| `enable_secure_boot`, `enable_integrity_monitoring` | `true` |
| `accelerator_type`, `accelerator_count` | `""`, `0` (no GPU). Type is required when count is above 0, e.g. `nvidia-l4` on `g2-standard-*` |
| `gpu_driver_version` | `LATEST` (`DEFAULT`, `LATEST` or `INSTALLATION_DISABLED`) |
| `labels` | `{}` |
| `taints` | `[]` |

The map key is the pool name. GKE cannot rename a pool, so changing a key replaces that pool.

⚠ At least one pool must have no taints. GKE's system pods (kube-dns, konnectivity-agent) cannot
tolerate custom taints and will not schedule; tainting the only pool took the test cluster down on
2026-08-30. The module rejects a configuration where every non-GPU pool is tainted (GKE taints GPU nodes when
non-GPU pools exist; a GPU-only cluster is allowed). Add an untainted pool
first, then taint the other one.

GPU pools: GKE installs the driver and taints the nodes `nvidia.com/gpu=present:NoSchedule`, so
GPU workloads need that toleration and a `nvidia.com/gpu` resource request.

`all` cannot be used as a pool name: the Google module applies the `all` entry of its label and
taint maps to every pool.

## Outputs

| Name | Notes |
|---|---|
| `endpoint` | Sensitive. IP endpoint |
| `endpoint_dns` | DNS endpoint. Use it for CI and kubectl: `gcloud container clusters get-credentials <name> --region <region> --project <project> --dns-endpoint` |
| `ca_certificate` | Sensitive, base64 |
| `cluster_name`, `cluster_id`, `project`, `region` | |
| `workload_identity_pool` | |
| `node_pools_names` | |

`endpoint`, `ca_certificate`, `cluster_name`, `project` and `region` match the outputs of
`modules/cloud/gcp/gke`. A Kubernetes or Helm provider outside the VPC must use
`https://${endpoint_dns}` as its host: the IP endpoint rejects external traffic unless
`master_authorized_networks` lists the caller.

## Changes that recreate the cluster

Cluster name, network, subnet, Pod and Service ranges, and setting a `master_ipv4_cidr_block`
later are ForceNew: the cluster and every workload on it are destroyed and recreated.
