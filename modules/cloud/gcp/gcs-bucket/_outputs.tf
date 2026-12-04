output "name" {
  description = "Bucket name."
  value       = module.bucket.name
}

output "url" {
  description = "Bucket URL (gs://<name>)."
  value       = module.bucket.url
}

output "self_link" {
  description = "Bucket self link."
  value       = module.bucket.bucket.self_link
}

output "workload_identity_members" {
  description = "Workload Identity principals granted on the bucket, as role and member."
  value       = values(local.workload_identity_members)
}
