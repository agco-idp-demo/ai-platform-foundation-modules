# AGCO management cluster on a Shared VPC.
#
# Same shape as the test management cluster: one untainted platform pool over two zones,
# private nodes, the IP endpoint closed to external traffic and the DNS endpoint open (IAM
# authorised). Connect with:
#
#   gcloud container clusters get-credentials <cluster_name> --region <region> \
#     --project <project_id> --dns-endpoint

terraform {
  required_version = ">= 1.9.0"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 7.39"
    }
  }
}

variable "project_id" {
  description = "Service project for the cluster."
  type        = string
}

variable "region" {
  type    = string
  default = "europe-west3"
}

variable "network_project_id" {
  description = "Shared VPC host project."
  type        = string
}

variable "network_name" {
  type = string
}

variable "subnetwork_name" {
  type = string
}

variable "pods_range_name" {
  type = string
}

variable "services_range_name" {
  type = string
}

variable "service_account_email" {
  description = "Existing node service account."
  type        = string
}

provider "google" {
  project = var.project_id
  region  = var.region
}

module "management_cluster" {
  source = "../../../../modules/agco/management_cluster"

  project_id   = var.project_id
  region       = var.region
  environment  = "example"
  cluster_name = "example-mgmt-gke"

  network_project_id  = var.network_project_id
  network_name        = var.network_name
  subnetwork_name     = var.subnetwork_name
  pods_range_name     = var.pods_range_name
  services_range_name = var.services_range_name

  service_account_email = var.service_account_email

  resource_labels = {
    managed-by  = "terraform"
    environment = "example"
  }

  # Example only: allow terraform destroy.
  deletion_protection = false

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

output "cluster_name" {
  value = module.management_cluster.cluster_name
}

output "endpoint_dns" {
  value = module.management_cluster.endpoint_dns
}
