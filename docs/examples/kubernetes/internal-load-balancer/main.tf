# Prometheus remote write reachable from other clusters in the VPC on a reserved internal address.

terraform {
  required_version = ">= 1.9.0"

  required_providers {
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = ">= 2.32, < 4"
    }
  }
}

variable "address" {
  description = "Reserved internal address."
  type        = string
}

module "prometheus_internal" {
  source = "../../../../modules/kubernetes/internal-load-balancer"

  namespace = "monitoring"

  services = {
    prometheus-internal = {
      address  = var.address
      selector = { "app.kubernetes.io/name" = "prometheus" }
      port     = 9090
    }
  }
}

output "addresses" {
  value = module.prometheus_internal.addresses
}
