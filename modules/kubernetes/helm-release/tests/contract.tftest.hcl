run "helm_input_contract" {
  command = plan

  variables {
    create        = false
    release_name  = "nginx"
    namespace     = "ai-platform"
    repository    = "https://charts.bitnami.com/bitnami"
    chart         = "nginx"
    chart_version = "18.1.5"
  }
}
