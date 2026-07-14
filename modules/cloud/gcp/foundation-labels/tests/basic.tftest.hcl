run "default_labels_contract" {
  command = plan

  variables {
    global_labels = {
      owner       = "platform"
      environment = "dev"
      cost_center = "1234"
    }
    resource_labels = {
      service = "ml-api"
    }
  }

  assert {
    condition     = output.missing_required_keys == []
    error_message = "All required keys must be present in merged labels."
  }
}
