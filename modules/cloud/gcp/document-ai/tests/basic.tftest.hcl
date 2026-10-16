mock_provider "google" {}

variables {
  project_id             = "test-project"
  processor_display_name = "invoice-ocr"
  processor_type         = "OCR_PROCESSOR"
}

run "processor_arguments_are_passed_through" {
  command = plan

  variables {
    location = "us"
  }

  assert {
    condition     = google_document_ai_processor.this.type == "OCR_PROCESSOR"
    error_message = "processor_type must be passed to the processor."
  }

  assert {
    condition     = google_document_ai_processor.this.location == "us"
    error_message = "location must be passed to the processor."
  }

  assert {
    condition     = google_document_ai_processor.this.project == "test-project"
    error_message = "project_id must be passed to the processor."
  }
}

run "empty_kms_key_becomes_null" {
  command = plan

  assert {
    condition     = google_document_ai_processor.this.kms_key_name == null
    error_message = "An empty kms_key_name must fall back to Google-managed encryption (null)."
  }
}

run "kms_key_is_passed_when_set" {
  command = plan

  variables {
    kms_key_name = "projects/p/locations/eu/keyRings/r/cryptoKeys/k"
  }

  assert {
    condition     = google_document_ai_processor.this.kms_key_name == "projects/p/locations/eu/keyRings/r/cryptoKeys/k"
    error_message = "kms_key_name must be passed to the processor when set."
  }
}

run "display_name_includes_env_when_set" {
  command = apply

  variables {
    env = "test"
  }

  assert {
    condition     = startswith(google_document_ai_processor.this.display_name, "invoice-ocr-test-")
    error_message = "The display name must be <name>-<env>-<suffix>."
  }
}

run "display_name_omits_env_when_empty" {
  command = apply

  assert {
    condition     = can(regex("^invoice-ocr-[a-z]{4}$", google_document_ai_processor.this.display_name))
    error_message = "Without env the display name must be <name>-<suffix>."
  }
}

run "single_region_location_is_rejected" {
  command = plan

  variables {
    location = "europe-west3"
  }

  expect_failures = [var.location]
}

run "unknown_env_is_rejected" {
  command = plan

  variables {
    env = "dev"
  }

  expect_failures = [var.env]
}
