locals {
  normalized_global_labels = {
    for k, v in var.global_labels : replace(lower(k), "-", "_") => lower(v)
  }

  normalized_resource_labels = {
    for k, v in var.resource_labels : replace(lower(k), "-", "_") => lower(v)
  }

  merged_labels = merge(local.normalized_global_labels, local.normalized_resource_labels)
}
