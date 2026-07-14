output "tags" {
  description = "Computed Azure tags map."
  value       = local.merged_tags
}

output "missing_required_keys" {
  description = "Required keys missing from computed tags."
  value = [
    for key in var.required_keys : key
    if !contains(keys(local.merged_tags), key)
  ]
}
