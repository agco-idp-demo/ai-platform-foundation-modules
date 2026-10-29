# External Service

Creates Kubernetes Services without a selector, each with an EndpointSlice pointing at an IPv4
address outside the cluster. Pods then reach that address by a cluster DNS name
(`<name>.<namespace>.svc.cluster.local`) instead of an IP in their configuration.

Typical use: an internal load balancer in another cluster, whose reserved address comes from another
Terraform unit's output.

## Usage

```hcl
module "mgmt_endpoints" {
  source = "git::https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules.git//modules/kubernetes/external-service?ref=<tag>"

  namespace = "monitoring"

  services = {
    mgmt-prometheus   = { address = dependency.addresses.outputs.addresses["prometheus-internal"], port = 9090 }
    mgmt-loki-gateway = { address = dependency.addresses.outputs.addresses["loki-internal"], port = 80 }
  }
}
```

## Inputs

| Name | Default | Notes |
|---|---|---|
| `namespace` | – | Must exist |
| `services` | – (required, non-empty) | Map keyed by Service name: `address` (IPv4), `port`, `target_port` (default `port`), `port_name` (default `http`), `protocol` (`TCP` or `UDP`, default `TCP`), `app_protocol` (default `http`) |
| `labels` | `{}` | On Services and EndpointSlices |

## Outputs

| Name | Notes |
|---|---|
| `hostnames` | Cluster DNS name of each Service, keyed by name |

## Notes

- The EndpointSlice is labelled `endpointslice.kubernetes.io/managed-by: terraform`, so the
  EndpointSlice controller leaves it alone.
- There is no health checking: the endpoint is always ready. The target behind the address (for
  example an internal load balancer) does its own.
- Changing an address updates the EndpointSlice in place; the Service and its DNS name stay.
