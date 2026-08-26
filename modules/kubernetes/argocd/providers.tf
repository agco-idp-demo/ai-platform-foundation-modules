terraform {
  required_providers {
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = ">= 2.30"
    }

    google = {
      source  = "hashicorp/google"
      version = "~> 7.24"
    }
  }
}
