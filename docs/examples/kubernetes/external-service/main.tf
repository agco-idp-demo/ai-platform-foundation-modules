# Cluster DNS names for two endpoints on another cluster's internal load balancers.

terraform {
  required_version = ">= 1.9.0"

  required_providers {
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = ">= 2.32, < 4"
    }
  }
}

variable "prometheus_address" {
  description = "Internal load balancer address of the central Prometheus."
  type        = string
}

variable "loki_address" {
  description = "Internal load balancer address of the central Loki gateway."
  type        = string
}

module "central_observability" {
  source = "../../../../modules/kubernetes/external-service"

  namespace = "monitoring"

  services = {
    mgmt-prometheus   = { address = var.prometheus_address, port = 9090 }
    mgmt-loki-gateway = { address = var.loki_address, port = 80 }
  }
}

output "hostnames" {
  value = module.central_observability.hostnames
}
