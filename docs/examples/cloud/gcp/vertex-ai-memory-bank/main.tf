# Memory Bank for an agent: memories about each user's preferences and explicit instructions,
# kept for 30 days, extracted with Gemini and searched with text-embedding-005.

terraform {
  required_version = ">= 1.9.0"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = ">= 8.2, < 9"
    }
  }
}

variable "project_id" {
  description = "Project of the engine."
  type        = string
}

module "memory_bank" {
  source = "../../../../../modules/cloud/gcp/vertex-ai-memory-bank"

  project_id   = var.project_id
  region       = "europe-west4"
  display_name = "advisor-memory"
  description  = "Long-term memory of the advisor agent."
  labels       = { managed-by = "terraform", owner = "ai-platform", application = "advisor" }

  generation_model = "gemini-2.5-flash"
  embedding_model  = "text-embedding-005"

  ttl = { default_ttl = "2592000s" }

  customization_configs = [{
    scope_keys     = ["user_id"]
    managed_topics = ["USER_PREFERENCES", "EXPLICIT_INSTRUCTIONS"]
  }]
}

output "memory_bank_id" {
  description = "Resource name the application uses."
  value       = module.memory_bank.id
}
