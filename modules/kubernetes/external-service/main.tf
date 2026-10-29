###############################################
#  External service
#
#  A Service without a selector plus its EndpointSlice, so pods reach an address outside the
#  cluster (for example an internal load balancer in another cluster) by a cluster DNS name.
#  The address comes from the caller, typically another unit's output, never from manifests.
###############################################

resource "kubernetes_service_v1" "service" {
  for_each = var.services

  metadata {
    name      = each.key
    namespace = var.namespace
    labels    = var.labels
  }

  spec {
    type = "ClusterIP"

    port {
      name        = each.value.port_name
      port        = each.value.port
      target_port = coalesce(each.value.target_port, each.value.port)
      protocol    = each.value.protocol
    }
  }
}

resource "kubernetes_endpoint_slice_v1" "endpoints" {
  for_each = var.services

  metadata {
    name      = each.key
    namespace = var.namespace
    labels = merge(var.labels, {
      "kubernetes.io/service-name"             = kubernetes_service_v1.service[each.key].metadata[0].name
      "endpointslice.kubernetes.io/managed-by" = "terraform"
    })
  }

  address_type = "IPv4"

  endpoint {
    addresses = [each.value.address]

    condition {
      ready = true
    }
  }

  port {
    name         = each.value.port_name
    port         = coalesce(each.value.target_port, each.value.port)
    protocol     = each.value.protocol
    app_protocol = each.value.app_protocol
  }
}
