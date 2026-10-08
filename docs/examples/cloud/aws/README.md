# AWS Examples

module "foundation_tags" {
  source = "../../../../modules/cloud/aws/foundation-tags"

  global_tags = {
    owner       = "ai-platform"
    environment = "dev"
    cost_center = "1234"
  }

  resource_tags = {
    service = "model-registry"
  }
}

output "tags" {
  value = module.foundation_tags.tags
}
