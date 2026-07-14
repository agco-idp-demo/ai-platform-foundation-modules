output "release_name" {
  description = "Helm release name."
  value       = var.release_name
}

output "namespace" {
  description = "Helm release namespace."
  value       = var.namespace
}

output "chart" {
  description = "Helm chart details."
  value = {
    repository = var.repository
    name       = var.chart
    version    = var.chart_version
  }
}
