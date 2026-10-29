###############################################
#  Internal load balancer
#
#  LoadBalancer Services on a GKE internal passthrough Network Load Balancer, each on a reserved
#  internal address. The address comes from the caller, typically another unit's output, so it is
#  never written in manifests.
#
#  spec.loadBalancerIP is used because the address-name annotation
#  (networking.gke.io/load-balancer-ip-addresses) needs GKE subsetting on internal Services.
#  externalTrafficPolicy Local makes the load balancer health check use the Service's
#  healthCheckNodePort (in the NodePort range) instead of kube-proxy's port 10256.
###############################################

resource "kubernetes_service_v1" "service" {
  for_each = var.services

  metadata {
    name      = each.key
    namespace = var.namespace
    labels    = var.labels
    annotations = {
      "networking.gke.io/load-balancer-type" = "Internal"
    }
  }

  spec {
    type                    = "LoadBalancer"
    load_balancer_ip        = each.value.address
    external_traffic_policy = "Local"
    selector                = each.value.selector

    port {
      name        = each.value.port_name
      port        = each.value.port
      target_port = coalesce(each.value.target_port, tostring(each.value.port))
      protocol    = each.value.protocol
    }
  }

  wait_for_load_balancer = true
}
