terraform {
  required_version = ">= 1.9.0"

  # context_spec.memory_bank_config first appears in google 8.2.0.
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = ">= 8.2, < 9"
    }
  }
}
