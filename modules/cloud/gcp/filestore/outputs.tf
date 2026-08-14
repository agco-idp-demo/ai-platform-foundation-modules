output "filestore_ip_address" {
  description = "IP address of the Filestore instance"
  value       = google_filestore_instance.filestore.networks[0].ip_addresses[0]
}

output "filestore_share_name" {
  description = "Name of the Filestore share"
  value       = google_filestore_instance.filestore.file_shares[0].name
}

output "filestore_location" {
  description = "Location of the Filestore instance"
  value       = google_filestore_instance.filestore.location
}

output "filestore_instance_name" {
  description = "Name of the Filestore instance"
  value       = google_filestore_instance.filestore.name
}