run "default_tags_contract" {
  command = plan

  variables {
    global_tags = {
      owner       = "platform"
      environment = "dev"
      cost_center = "1234"
    }
    resource_tags = {
      service = "ml-api"
    }
  }

  assert {
    condition     = output.missing_required_keys == []
    error_message = "All required keys must be present in merged tags."
  }
}
