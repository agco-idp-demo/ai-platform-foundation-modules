# AGCO Cloud Armor Policy

Creates a global Cloud Armor backend security policy on Google's
[`cloud-armor` module](https://registry.terraform.io/modules/GoogleCloudPlatform/cloud-armor/google/latest)
(pinned to `9.0.0`). It is meant for external Application Load Balancers, for example a public
GKE Gateway, where a `GCPBackendPolicy` refers to the policy by name.

The policy must exist before the Gateway refers to it; GKE reports "The given security policy
does not exist" otherwise. A runnable example is in
[`docs/examples/cloud/gcp/cloud-armor-policy`](../../../../docs/examples/cloud/gcp/cloud-armor-policy).

## Usage

```hcl
module "gateway_policy" {
  source = "git::https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules.git//modules/cloud/gcp/cloud-armor-policy?ref=<tag>"

  project_id = "prj-t-ai-plt-mgmt-asig"
  name       = "ai-plt-mgmt-asi-test-public-gateway"

  waf_rules = {
    sqli = { priority = 1000, target_rule_set = "sqli-v33-stable" }
    xss  = { priority = 1001, target_rule_set = "xss-v33-stable" }
  }
}
```

## Inputs

| Name | Default | Notes |
|---|---|---|
| `project_id` | – | |
| `name` | – | ForceNew |
| `description` | `null` | |
| `default_rule_action` | `allow` | `allow`, `deny(403)`, `deny(404)` or `deny(502)` |
| `waf_rules` | `{}` | Map keyed by rule name: `priority`, `target_rule_set` (for example `sqli-v33-stable`), `sensitivity_level` (0–4, default 1), `action` (default `deny(403)`), `preview` (default `true`: log only) |
| `ip_rules` | `{}` | Map keyed by rule name: `priority`, `action`, `src_ip_ranges` (1–10), `preview` (default `false`) |
| `adaptive_protection` | `false` | Layer 7 DDoS detection |
| `log_level` | `NORMAL` | `NORMAL` or `VERBOSE` |
| `labels` | `{}` | |

## Outputs

| Name | Notes |
|---|---|
| `name` | Policy name, used in a `GCPBackendPolicy` |
| `self_link` | |

## Permissions

The deployer needs `compute.securityPolicies.create` and related permissions in the project, for
example `roles/compute.securityAdmin` or `roles/compute.admin`.

## Rule sets start in preview

WAF rule sets default to `preview = true`: Cloud Armor logs what it would block but blocks
nothing. Check the matches in the load balancer logs, add exclusions where needed, then set
`preview = false`.
