output "name" {
  description = "Policy name, as referenced by a GKE GCPBackendPolicy or BackendConfig."
  value       = module.policy.policy.name
}

output "self_link" {
  description = "Policy self link."
  value       = module.policy.policy.self_link
}
