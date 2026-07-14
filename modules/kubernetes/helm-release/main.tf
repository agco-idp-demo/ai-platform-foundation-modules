resource "helm_release" "this" {
  count = var.create ? 1 : 0

  name             = var.release_name
  namespace        = var.namespace
  repository       = var.repository
  chart            = var.chart
  version          = var.chart_version
  create_namespace = false
  atomic           = var.atomic
  timeout          = var.timeout_seconds
  cleanup_on_fail  = var.cleanup_on_fail

  values = var.values_yaml
}
