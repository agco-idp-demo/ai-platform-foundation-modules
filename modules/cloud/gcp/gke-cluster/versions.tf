terraform {
  required_version = ">= 1.9.0"

  # Lower bounds follow the pinned Google module (kubernetes-engine 45.0.0): it needs google
  # >= 7.39 and declares the kubernetes and random providers even when nothing uses them.
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 7.39"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = ">= 2.10, < 4"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 2.1"
    }
  }
}
