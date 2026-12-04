terraform {
  required_version = ">= 1.9.0"

  # Bounds follow the pinned Google module (cloud-storage 12.4.1, simple_bucket), which needs
  # google >= 6.37 and < 9.
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = ">= 6.37, < 9"
    }
  }
}
