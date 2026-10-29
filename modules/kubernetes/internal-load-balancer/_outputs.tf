output "addresses" {
  description = "Load balancer IP of each Service once provisioned, keyed by name."
  value       = { for name, service in kubernetes_service_v1.service : name => try(service.status[0].load_balancer[0].ingress[0].ip, null) }
}
