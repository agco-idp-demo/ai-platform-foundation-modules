output "labels" {
  description = "Computed GCP labels map."
  value       = local.merged_labels
}

output "missing_required_keys" {
  description = "Required keys missing from computed labels."
  value = [
    for key in var.required_keys : key
    if !contains(keys(local.merged_labels), key)
  ]
}
