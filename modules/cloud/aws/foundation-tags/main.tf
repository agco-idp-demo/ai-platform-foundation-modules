locals {
  merged_tags = merge(var.global_tags, var.resource_tags)
}
