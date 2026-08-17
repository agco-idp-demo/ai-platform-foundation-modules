output "endpoint" {
  description = "GKE API endpoint"
  value       = google_container_cluster.gke_cluster.endpoint
}

output "ca_certificate" {
  description = "GKE cluster CA certificate"
  value       = try(google_container_cluster.gke_cluster.master_auth[0].cluster_ca_certificate, null)
}

output "cluster_name" {
  description = "GKE cluster name"
  value       = google_container_cluster.gke_cluster.name
}

output "project" {
  description = "GCP project ID"
  value       = google_container_cluster.gke_cluster.project
}

output "region" {
  description = "Region where GKE is deployed"
  value       = google_container_cluster.gke_cluster.location
}
