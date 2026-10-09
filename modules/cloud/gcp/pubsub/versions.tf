# Terraform and Google provider versions this module supports.

terraform {
  required_version = ">= 1.3"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = ">= 6, < 8"
    }
    google-beta = {
      source  = "hashicorp/google-beta"
      version = ">= 6, < 8"
    }
  }
}
