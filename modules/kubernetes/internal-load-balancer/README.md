# Internal Load Balancer

Creates Kubernetes `LoadBalancer` Services on a GKE internal passthrough Network Load Balancer, each
on a reserved internal address. Used to let another cluster in the same VPC reach a workload.

The address is an input, typically the output of a unit that reserves it (for example
`cloud/gcp/compute-address`), so it is never written in manifests.

## Usage

```hcl
module "internal_lb" {
  source = "git::https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules.git//modules/kubernetes/internal-load-balancer?ref=<tag>"

  namespace = "monitoring"

  services = {
    prometheus-internal = {
      address  = dependency.addresses.outputs.addresses["prometheus-internal"]
      selector = { "app.kubernetes.io/name" = "prometheus" }
      port     = 9090
    }
  }
}
```

## Inputs

| Name | Default | Notes |
|---|---|---|
| `namespace` | – | Must exist |
| `services` | – (required, non-empty) | Map keyed by Service name: `address` (reserved internal IPv4), `selector` (non-empty), `port`, `target_port` (number or port name, default `port`), `port_name` (default `http`), `protocol` (`TCP` or `UDP`, default `TCP`) |
| `labels` | `{}` | |

## Outputs

| Name | Notes |
|---|---|
| `addresses` | Load balancer IP of each Service once provisioned |

## Design

- `spec.loadBalancerIP` is used rather than the `networking.gke.io/load-balancer-ip-addresses`
  annotation, which needs GKE subsetting for internal Services.
- `externalTrafficPolicy: Local`: the load balancer health check targets the Service's
  `healthCheckNodePort` (NodePort range), and only nodes running a selected pod receive traffic.
  Allow the Google health check ranges (`35.191.0.0/16`, `130.211.0.0/22`) to the NodePort range on
  the nodes.
- In a Shared VPC, GKE cannot create the load balancer firewall rules in the host project and logs
  a warning; the client-to-node traffic must be allowed by existing rules.
- The apply waits until the load balancer has its address.
