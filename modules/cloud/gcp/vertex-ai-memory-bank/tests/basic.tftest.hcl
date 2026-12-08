# Contract tests for the vertex-ai-memory-bank module.
#
# mock_provider is required: the Validate workflow has no GCP credentials, so a real provider
# would fail to configure.

mock_provider "google" {}

variables {
  project_id   = "test-project"
  region       = "europe-west4"
  display_name = "sample-memory"
  labels       = { environment = "test" }
}

run "defaults" {
  command = plan

  assert {
    condition     = google_vertex_ai_reasoning_engine.memory_bank.deletion_policy == "PREVENT"
    error_message = "The engine must be protected from deletion by default."
  }

  assert {
    condition     = length(google_vertex_ai_reasoning_engine.memory_bank.context_spec[0].memory_bank_config) == 1
    error_message = "A Memory Bank must always be configured."
  }

  assert {
    condition     = length(google_vertex_ai_reasoning_engine.memory_bank.context_spec[0].memory_bank_config[0].generation_config) == 0
    error_message = "No generation model without var.generation_model (service default)."
  }

  assert {
    condition     = length(google_vertex_ai_reasoning_engine.memory_bank.encryption_spec) == 0
    error_message = "Google-managed encryption without var.kms_key_name."
  }

  assert {
    condition     = google_vertex_ai_reasoning_engine.memory_bank.labels == tomap({ environment = "test" })
    error_message = "The engine must carry the labels."
  }
}

run "model_ids_become_full_paths" {
  command = plan

  variables {
    generation_model = "gemini-2.5-flash"
    embedding_model  = "projects/other/locations/europe-west4/publishers/google/models/text-embedding-005"
  }

  assert {
    condition     = google_vertex_ai_reasoning_engine.memory_bank.context_spec[0].memory_bank_config[0].generation_config[0].model == "projects/test-project/locations/europe-west4/publishers/google/models/gemini-2.5-flash"
    error_message = "A bare model ID must become the full publisher model path."
  }

  assert {
    condition     = google_vertex_ai_reasoning_engine.memory_bank.context_spec[0].memory_bank_config[0].similarity_search_config[0].embedding_model == "projects/other/locations/europe-west4/publishers/google/models/text-embedding-005"
    error_message = "A full model path must be used as given."
  }
}

run "ttl_topics_and_cmek" {
  command = plan

  variables {
    kms_key_name = "projects/kms/locations/europe-west4/keyRings/ring/cryptoKeys/key"
    ttl = {
      memory_revision_default_ttl = "86400s"
      granular                    = { create_ttl = "2592000s", generate_created_ttl = "2592000s" }
    }
    customization_configs = [{
      scope_keys     = ["user_id"]
      managed_topics = ["USER_PREFERENCES", "EXPLICIT_INSTRUCTIONS"]
      custom_topics  = [{ label = "dealer", description = "Dealers the user works with." }]
    }]
  }

  assert {
    condition     = google_vertex_ai_reasoning_engine.memory_bank.context_spec[0].memory_bank_config[0].ttl_config[0].granular_ttl_config[0].create_ttl == "2592000s"
    error_message = "Granular TTLs must be set."
  }

  assert {
    condition     = length(google_vertex_ai_reasoning_engine.memory_bank.context_spec[0].memory_bank_config[0].customization_configs[0].memory_topics) == 3
    error_message = "Managed and custom topics must all be set."
  }

  assert {
    condition     = google_vertex_ai_reasoning_engine.memory_bank.encryption_spec[0].kms_key_name == "projects/kms/locations/europe-west4/keyRings/ring/cryptoKeys/key"
    error_message = "The KMS key must be set."
  }
}

run "rejects_empty_labels" {
  command = plan

  variables {
    labels = {}
  }

  expect_failures = [var.labels]
}

run "rejects_unknown_deletion_policy" {
  command = plan

  variables {
    deletion_policy = "KEEP"
  }

  expect_failures = [var.deletion_policy]
}

run "rejects_bad_ttl" {
  command = plan

  variables {
    ttl = { default_ttl = "30d" }
  }

  expect_failures = [var.ttl]
}

run "rejects_unknown_topic" {
  command = plan

  variables {
    customization_configs = [{ managed_topics = ["EVERYTHING"] }]
  }

  expect_failures = [var.customization_configs]
}
