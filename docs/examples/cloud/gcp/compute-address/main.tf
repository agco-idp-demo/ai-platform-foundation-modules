# Internal addresses in a Shared VPC subnet for internal load balancers on a GKE cluster.
#
# The addresses are reserved in the service project; the subnet belongs to the host project. The
# deployer needs compute.networkUser on the host project or on the subnet.

terraform {
  required_version = ">= 1.9.0"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = ">= 5.2, < 9"
    }
  }
}

variable "project_id" {
  description = "Service project the addresses are reserved in."
  type        = string
}

variable "subnetwork" {
  description = "Self link of the Shared VPC subnet."
  type        = string
}

module "internal_addresses" {
  source = "../../../../../modules/cloud/gcp/compute-address"

  project_id = var.project_id
  subnetwork = var.subnetwork

  addresses = {
    mgmt-prometheus-internal = { description = "Prometheus remote write (9090)." }
    mgmt-loki-internal       = { description = "Loki gateway (80)." }
  }
}

output "addresses" {
  value = module.internal_addresses.addresses
}
