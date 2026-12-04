# Cloud Armor policy for a public GKE Gateway: OWASP rule sets in preview (log only) and an
# allow-all default rule. Attach it with a GCPBackendPolicy (spec.default.securityPolicy = name).

terraform {
  required_version = ">= 1.9.0"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = ">= 7.17, < 9"
    }
    google-beta = {
      source  = "hashicorp/google-beta"
      version = ">= 7.17, < 9"
    }
  }
}

variable "project_id" {
  description = "Project the policy is created in."
  type        = string
}

module "gateway_policy" {
  source = "../../../../../modules/cloud/gcp/cloud-armor-policy"

  project_id = var.project_id
  name       = "public-gateway"

  waf_rules = {
    sqli = { priority = 1000, target_rule_set = "sqli-v33-stable" }
    xss  = { priority = 1001, target_rule_set = "xss-v33-stable" }
  }
}

output "policy_name" {
  value = module.gateway_policy.name
}
