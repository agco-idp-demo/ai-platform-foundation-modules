mock_provider "google" {}

variables {
  project_id = "prj-ai-platform-sandbox-j6vv"
  location   = "europe-west4"
  labels = {
    managed-by  = "terragrunt"
    environment = "sandbox"
    application = "agentops"
  }
  templates = {
    "agco-agentops-input" = {
      enable_pi_and_jailbreak = true
      pi_confidence_level     = "MEDIUM_AND_ABOVE"
      enable_malicious_uri    = true
      enable_sdp_basic        = false
      rai_filters = [
        { filter_type = "DANGEROUS", confidence_level = "MEDIUM_AND_ABOVE" },
        { filter_type = "HARASSMENT", confidence_level = "MEDIUM_AND_ABOVE" },
        { filter_type = "HATE_SPEECH", confidence_level = "MEDIUM_AND_ABOVE" },
        { filter_type = "SEXUALLY_EXPLICIT", confidence_level = "MEDIUM_AND_ABOVE" },
      ]
    }
    "agco-agentops-output" = {
      enable_pi_and_jailbreak = false
      pi_confidence_level     = "MEDIUM_AND_ABOVE"
      enable_malicious_uri    = true
      enable_sdp_basic        = true
      rai_filters = [
        { filter_type = "DANGEROUS", confidence_level = "MEDIUM_AND_ABOVE" },
        { filter_type = "HARASSMENT", confidence_level = "MEDIUM_AND_ABOVE" },
        { filter_type = "HATE_SPEECH", confidence_level = "MEDIUM_AND_ABOVE" },
        { filter_type = "SEXUALLY_EXPLICIT", confidence_level = "MEDIUM_AND_ABOVE" },
      ]
    }
  }
}

run "provisions_input_and_output_templates" {
  command = plan

  assert {
    condition     = google_model_armor_template.templates["agco-agentops-input"].location == "europe-west4"
    error_message = "Input template location must be europe-west4."
  }

  assert {
    condition     = google_model_armor_template.templates["agco-agentops-input"].filter_config[0].pi_and_jailbreak_filter_settings[0].filter_enforcement == "ENABLED"
    error_message = "Input template must enable PI and jailbreak filter."
  }

  assert {
    condition     = google_model_armor_template.templates["agco-agentops-input"].filter_config[0].malicious_uri_filter_settings[0].filter_enforcement == "ENABLED"
    error_message = "Input template must enable malicious URI filter."
  }

  assert {
    condition     = length(google_model_armor_template.templates["agco-agentops-input"].filter_config[0].sdp_settings) == 0
    error_message = "Input template must not enable SDP basic filter when enable_sdp_basic is false."
  }

  assert {
    condition     = google_model_armor_template.templates["agco-agentops-output"].filter_config[0].sdp_settings[0].basic_config[0].filter_enforcement == "ENABLED"
    error_message = "Output template must enable SDP basic filter."
  }

  assert {
    condition     = length(google_model_armor_template.templates["agco-agentops-output"].filter_config[0].pi_and_jailbreak_filter_settings) == 0
    error_message = "Output template must not enable PI and jailbreak filter when enable_pi_and_jailbreak is false."
  }

  assert {
    condition     = length(google_model_armor_template.templates["agco-agentops-input"].filter_config[0].rai_settings[0].rai_filters) == 4
    error_message = "Input template must configure all 4 RAI filters."
  }
}

run "disabled_optional_filters_are_omitted" {
  command = plan

  variables {
    templates = {
      "minimal-template" = {
        enable_pi_and_jailbreak = false
        enable_malicious_uri    = false
        enable_sdp_basic        = false
        rai_filters             = []
      }
    }
  }

  assert {
    condition     = length(google_model_armor_template.templates["minimal-template"].filter_config[0].malicious_uri_filter_settings) == 0
    error_message = "Malicious URI filter must be omitted when enable_malicious_uri is false."
  }

  assert {
    condition     = length(google_model_armor_template.templates["minimal-template"].filter_config[0].rai_settings) == 0
    error_message = "RAI settings block must be omitted when rai_filters is empty."
  }
}

run "invalid_project_id_is_rejected" {
  command = plan

  variables {
    project_id = "Invalid_Project_ID"
  }

  expect_failures = [var.project_id]
}

run "invalid_pi_confidence_level_is_rejected" {
  command = plan

  variables {
    templates = {
      "bad-pi-level" = {
        pi_confidence_level = "INVALID_LEVEL"
      }
    }
  }

  expect_failures = [var.templates]
}

run "invalid_rai_filter_type_is_rejected" {
  command = plan

  variables {
    templates = {
      "bad-rai-type" = {
        rai_filters = [
          { filter_type = "UNKNOWN_FILTER", confidence_level = "HIGH" }
        ]
      }
    }
  }

  expect_failures = [var.templates]
}
