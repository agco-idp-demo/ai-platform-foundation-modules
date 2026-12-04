terraform {
  required_version = ">= 1.9.0"

  # Bounds follow the pinned Google module (cloud-armor 9.0.0), which needs google >= 7.17 and < 9.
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
