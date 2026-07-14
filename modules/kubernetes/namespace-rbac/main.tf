resource "kubernetes_namespace" "this" {
  count = var.create ? 1 : 0

  metadata {
    name   = var.namespace
    labels = var.labels
  }
}
