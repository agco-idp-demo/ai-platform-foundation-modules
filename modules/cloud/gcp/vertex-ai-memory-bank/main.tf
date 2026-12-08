###############################################
#  AGCO Vertex AI Memory Bank
#
#  A Vertex AI Agent Engine (reasoning engine) that only hosts a Memory Bank: long-term memory
#  for agents. No agent code is deployed to it. Applications reach the Memory Bank through
#  the engine's resource name (output `name`).
#
#  Plain resource: Google's vertex-ai Agent Engine module has no Memory Bank settings, and
#  context_spec needs google >= 8.2.
#
#  Fixed and not configurable: labels are required, and the engine is protected from deletion
#  unless deletion_policy says otherwise.
###############################################

resource "google_vertex_ai_reasoning_engine" "memory_bank" {
  project         = var.project_id
  region          = var.region
  display_name    = var.display_name
  description     = var.description
  labels          = var.labels
  deletion_policy = var.deletion_policy

  dynamic "encryption_spec" {
    for_each = var.kms_key_name == null ? [] : [var.kms_key_name]
    content {
      kms_key_name = encryption_spec.value
    }
  }

  context_spec {
    memory_bank_config {
      disable_memory_revisions = var.disable_memory_revisions

      dynamic "generation_config" {
        for_each = var.generation_model == null ? [] : [var.generation_model]
        content {
          model = local.generation_model
        }
      }

      dynamic "similarity_search_config" {
        for_each = var.embedding_model == null ? [] : [var.embedding_model]
        content {
          embedding_model = local.embedding_model
        }
      }

      dynamic "ttl_config" {
        for_each = var.ttl == null ? [] : [var.ttl]
        content {
          default_ttl                 = ttl_config.value.default_ttl
          memory_revision_default_ttl = ttl_config.value.memory_revision_default_ttl

          dynamic "granular_ttl_config" {
            for_each = ttl_config.value.granular == null ? [] : [ttl_config.value.granular]
            content {
              create_ttl           = granular_ttl_config.value.create_ttl
              generate_created_ttl = granular_ttl_config.value.generate_created_ttl
              generate_updated_ttl = granular_ttl_config.value.generate_updated_ttl
            }
          }
        }
      }

      dynamic "customization_configs" {
        for_each = var.customization_configs
        content {
          scope_keys                        = customization_configs.value.scope_keys
          enable_third_person_memories      = customization_configs.value.enable_third_person_memories
          disable_natural_language_memories = customization_configs.value.disable_natural_language_memories

          dynamic "memory_topics" {
            for_each = customization_configs.value.managed_topics
            content {
              managed_memory_topic {
                managed_topic_enum = memory_topics.value
              }
            }
          }

          dynamic "memory_topics" {
            for_each = customization_configs.value.custom_topics
            content {
              custom_memory_topic {
                label       = memory_topics.value.label
                description = memory_topics.value.description
              }
            }
          }
        }
      }
    }
  }
}
