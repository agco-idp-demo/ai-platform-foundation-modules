# Disables the Vertex AI default 24h GenAI cache on a project (zero-data retention).

terraform {
  required_version = ">= 1.9.0"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = ">= 7.6.0, < 8"
    }
  }
}

variable "project_id" {
  type = string
}

module "vertex_ai" {
  source = "../../../../../modules/cloud/gcp/vertex-ai"

  project_id = var.project_id
}

output "genai_cache_disabled" {
  value = module.vertex_ai.genai_cache_disabled
}
