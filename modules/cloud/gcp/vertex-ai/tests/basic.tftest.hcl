mock_provider "google" {}

variables {
  project_id = "test-project"
}

run "defaults_disable_the_cache" {
  command = plan

  assert {
    condition     = google_vertex_ai_cache_config.this.disable_cache == true
    error_message = "GenAI caching must be disabled by default."
  }

  assert {
    condition     = output.genai_cache_disabled == true
    error_message = "genai_cache_disabled must be true by default."
  }
}

run "disable_cache_false_is_honoured" {
  command = plan

  variables {
    disable_cache = false
  }

  assert {
    condition     = google_vertex_ai_cache_config.this.disable_cache == false
    error_message = "disable_cache = false must be passed to the resource."
  }
}

run "invalid_project_id_is_rejected" {
  command = plan

  variables {
    project_id = "Bad_Project"
  }

  expect_failures = [var.project_id]
}
