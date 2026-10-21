# endpoint, ca_certificate, cluster_name, project and region keep the names of the existing gke
# module's outputs. A provider connecting from outside the VPC (CI) must use endpoint_dns: the IP
# endpoint rejects external traffic unless master_authorized_networks lists the caller.

output "endpoint" {
  description = "Control plane IP endpoint. Reachable from outside the VPC only from master_authorized_networks; use endpoint_dns otherwise."
  value       = module.gke.endpoint
  sensitive   = true
}

output "endpoint_dns" {
  description = "DNS endpoint of the control plane. Use this to reach the cluster from CI or kubectl; the public IP endpoint accepts no external traffic unless master_authorized_networks is set."
  value       = module.gke.endpoint_dns
}

output "ca_certificate" {
  description = "Cluster CA certificate, base64 encoded."
  value       = module.gke.ca_certificate
  sensitive   = true
}

output "cluster_name" {
  description = "Name of the cluster."
  value       = module.gke.name
}

output "cluster_id" {
  description = "Full resource ID of the cluster."
  value       = module.gke.cluster_id
}

output "project" {
  description = "Project the cluster is in."
  value       = var.project_id
}

output "region" {
  description = "Region of the cluster."
  value       = module.gke.location
}

output "workload_identity_pool" {
  description = "Workload Identity pool, for binding Kubernetes service accounts to Google service accounts."
  value       = module.gke.identity_namespace
}

output "node_pools_names" {
  description = "Names of the node pools."
  # The Google module appends "" after its Linux and Windows pool lists; drop those.
  value = compact(module.gke.node_pools_names)
}
