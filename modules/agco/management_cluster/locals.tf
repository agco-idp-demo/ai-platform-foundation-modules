locals {
  # The Google module takes node pools as a list of maps, with labels and taints passed
  # separately per pool name.
  node_pools = [
    for name, p in var.node_pools : {
      name            = name
      machine_type    = p.machine_type
      node_locations  = join(",", p.node_locations)
      autoscaling     = true
      total_min_count = p.min_count
      total_max_count = p.max_count
      # Per zone, at creation only. Without it the Google module starts each zone at 1 node and
      # the autoscaler only grows the pool when pods are pending, so it can sit below min_count.
      initial_node_count = coalesce(
        p.initial_node_count,
        length(p.node_locations) > 0 ? ceil(p.min_count / length(p.node_locations)) : 1,
      )
      location_policy = p.location_policy
      disk_size_gb    = p.disk_size_gb
      disk_type       = p.disk_type
      image_type      = p.image_type
      spot            = p.spot
      service_account = var.service_account_email
      auto_repair     = p.auto_repair
      auto_upgrade    = p.auto_upgrade
      max_surge       = p.max_surge
      max_unavailable = p.max_unavailable

      enable_secure_boot          = p.enable_secure_boot
      enable_integrity_monitoring = p.enable_integrity_monitoring
    }
  ]

  node_pools_labels = merge(
    { all = { env = var.environment } },
    { for name, p in var.node_pools : name => p.labels },
  )

  node_pools_taints = merge(
    { all = [] },
    { for name, p in var.node_pools : name => p.taints },
  )
}
