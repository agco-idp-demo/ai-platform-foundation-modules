###############################################
#  AGCO compute address
#
#  A thin wrapper around Google's address module. The address resources come from Google; the
#  interface is this module's own.
#
#  One Google module instance per address, keyed by name. The Google module takes parallel lists
#  and creates the addresses by list index, so removing an entry from the middle would recreate
#  every address after it and hand out new IPs.
###############################################

module "address" {
  source  = "terraform-google-modules/address/google"
  version = "5.1.0"

  for_each = var.addresses

  project_id   = var.project_id
  region       = var.region
  global       = var.global
  address_type = var.address_type
  subnetwork   = var.subnetwork
  purpose      = var.purpose
  network_tier = var.network_tier
  ip_version   = var.ip_version
  labels       = var.labels

  names        = [each.key]
  addresses    = [each.value.address == null ? "" : each.value.address]
  descriptions = each.value.description == null ? [] : [each.value.description]
}
