# AGCO Compute Address

Reserves regional internal, regional external or global external IP addresses on Google's
[`address` module](https://registry.terraform.io/modules/terraform-google-modules/address/google/latest)
(pinned to `5.1.0`).

The address resources come from Google. The interface is this module's own. A runnable example is
in [`docs/examples/cloud/gcp/compute-address`](../../../../docs/examples/cloud/gcp/compute-address).

## Why one Google module instance per address

The Google module takes parallel lists (`names`, `addresses`, `descriptions`) and creates the
addresses by list index. Removing an entry from the middle recreates every address after it, and a
recreated address can get a different IP. This module takes a map keyed by name and calls the
Google module once per entry, so each address is independent.

## Usage

```hcl
module "internal_addresses" {
  source = "git::https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules.git//modules/cloud/gcp/compute-address?ref=<tag>"

  project_id = "prj-t-ai-plt-mgmt-asig"
  subnetwork = "https://www.googleapis.com/compute/v1/projects/prj-t-svpc-s8xm/regions/europe-west3/subnetworks/agco-t-eu-west3-sb-01"

  addresses = {
    ai-plt-mgmt-asi-test-prometheus-internal = { description = "Prometheus remote write (9090)." }
    ai-plt-mgmt-asi-test-loki-internal       = { address = "10.0.0.10" }
  }
}
```

A global external address for an external HTTPS load balancer:

```hcl
module "grafana_address" {
  source = "..."

  project_id   = "prj-t-ai-plt-mgmt-asig"
  address_type = "EXTERNAL"
  global       = true
  addresses    = { ai-plt-mgmt-asi-test-grafana = {} }
}
```

## Inputs

| Name | Default | Notes |
|---|---|---|
| `project_id` | – | |
| `addresses` | – (required, non-empty) | Map keyed by address name: `address` (optional, pins the IP; otherwise GCP picks one), `description` (optional) |
| `region` | `europe-west3` | Ignored for global addresses |
| `address_type` | `INTERNAL` | `INTERNAL` or `EXTERNAL` |
| `global` | `false` | Global addresses; only with `EXTERNAL` |
| `subnetwork` | `""` | Full subnet self link; required for `INTERNAL`. For a Shared VPC, the host project's subnet |
| `purpose` | `GCE_ENDPOINT` | `GCE_ENDPOINT` or `SHARED_LOADBALANCER_VIP`; `INTERNAL` only |
| `network_tier` | `PREMIUM` | Regional `EXTERNAL` only |
| `ip_version` | `IPV4` | Global only |
| `labels` | `{}` | Regional addresses only |

## Outputs

| Name | Notes |
|---|---|
| `addresses` | IP of each address, keyed by name |
| `self_links` | Self link of each address, keyed by name |

## Permissions

For `INTERNAL` addresses in a Shared VPC, the deployer needs `compute.subnetworks.use` on the host
subnet (`roles/compute.networkUser`), as well as `compute.addresses.create` in the service project.

## Changes that recreate an address

Every input except `labels` and `description` is ForceNew. A recreated address can get a different
IP unless `address` pins it; anything that uses the IP (a Service `loadBalancerIP`, a DNS record)
must then be updated.
