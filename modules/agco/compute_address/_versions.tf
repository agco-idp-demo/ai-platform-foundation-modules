terraform {
  required_version = ">= 1.9.0"

  # Bounds follow the pinned Google module (address 5.1.0), which needs google >= 5.2 and < 9.
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = ">= 5.2, < 9"
    }
  }
}
