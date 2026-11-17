# Contract tests for the cloud_armor_policy module.
#
# mock_provider is required: the Validate workflow has no GCP credentials, so a real provider
# would fail to configure.

mock_provider "google" {}
mock_provider "google-beta" {}

variables {
  project_id = "test-project"
  name       = "test-gateway-policy"
  waf_rules = {
    sqli = { priority = 1000, target_rule_set = "sqli-v33-stable" }
  }
  ip_rules = {
    blocked = { priority = 500, action = "deny(403)", src_ip_ranges = ["203.0.113.0/24"] }
  }
}

run "rules_are_passed_through" {
  command = plan

  assert {
    condition     = module.policy.policy.name == "test-gateway-policy"
    error_message = "The policy name must be passed through."
  }
}

run "bad_name_is_rejected" {
  command = plan

  variables {
    name = "Bad_Name"
  }

  expect_failures = [var.name]
}

run "unknown_default_action_is_rejected" {
  command = plan

  variables {
    default_rule_action = "deny(401)"
  }

  expect_failures = [var.default_rule_action]
}

run "too_many_ranges_are_rejected" {
  command = plan

  variables {
    ip_rules = {
      wide = { priority = 600, action = "allow", src_ip_ranges = [for i in range(11) : "10.0.${i}.0/24"] }
    }
  }

  expect_failures = [var.ip_rules]
}

run "sensitivity_out_of_range_is_rejected" {
  command = plan

  variables {
    waf_rules = {
      xss = { priority = 1001, target_rule_set = "xss-v33-stable", sensitivity_level = 5 }
    }
  }

  expect_failures = [var.waf_rules]
}
