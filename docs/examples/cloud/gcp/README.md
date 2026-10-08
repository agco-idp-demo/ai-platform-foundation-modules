# GCP Examples

module "foundation_labels" {
  source = "../../../../modules/cloud/gcp/foundation-labels"

  global_labels = {
    owner       = "ai-platform"
    environment = "dev"
    cost_center = "1234"
  }

  resource_labels = {
    service = "inference-api"
  }
}

output "labels" {
  value = module.foundation_labels.labels
}
