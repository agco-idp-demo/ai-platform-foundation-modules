# AZURE Examples

module "foundation_tags" {
  source = "../../../../modules/cloud/azure/foundation-tags"

  global_tags = {
    owner       = "ai-platform"
    environment = "dev"
    cost_center = "1234"
  }

  resource_tags = {
    service = "feature-store"
  }
}

output "tags" {
  value = module.foundation_tags.tags
}
