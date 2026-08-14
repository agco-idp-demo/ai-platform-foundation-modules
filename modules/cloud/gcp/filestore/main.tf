resource "google_filestore_instance" "filestore" {
  project  = var.project
  name     = var.filestore_name
  location = "${var.region}-${var.zone}"
  tier     = var.filestore_tier

  file_shares {
    capacity_gb = var.filestore_capacity_gb
    name        = var.filestore_share_name
  }

  networks {
    network      = var.filestore_network_name
    modes        = ["MODE_IPV4"]
    connect_mode = var.filestore_network_mode
  }
}