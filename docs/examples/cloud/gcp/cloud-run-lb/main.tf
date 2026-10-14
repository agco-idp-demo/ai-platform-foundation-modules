# Global external load balancer in front of a Cloud Run service.
#
# Starts HTTP-only. To move to HTTPS, set enable_ssl = true and pass the certificate
# through ssl_certificate_names (existing cert, by name), ssl_certificates (existing
# cert, by self link) or ssl_certificate_pem (PEM content).

terraform {
  required_version = ">= 1.9.0"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = ">= 6, < 8"
    }
  }
}

variable "project_id" {
  type = string
}

variable "region" {
  type    = string
  default = "europe-west3"
}

variable "enable_ssl" {
  type    = bool
  default = false
}

variable "ssl_certificate_names" {
  type    = list(string)
  default = []
}

module "cloud_run_lb" {
  source = "../../../../../modules/cloud/gcp/cloud-run-lb"

  project_id = var.project_id
  name       = "example"
  region     = var.region

  backends = {
    app = { service_name = "example-service" }
  }

  enable_ssl            = var.enable_ssl
  ssl_certificate_names = var.ssl_certificate_names
}

output "ip_address" {
  value = module.cloud_run_lb.ip_address
}

output "url" {
  value = module.cloud_run_lb.url
}
