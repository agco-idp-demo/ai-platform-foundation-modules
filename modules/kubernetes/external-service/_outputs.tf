output "hostnames" {
  description = "Cluster DNS name of each Service, keyed by name."
  value       = { for name, service in kubernetes_service_v1.service : name => "${name}.${var.namespace}.svc.cluster.local" }
}
