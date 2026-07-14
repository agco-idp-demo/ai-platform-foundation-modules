terraform {
  required_version = ">= 1.9.0"

  required_providers {
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.32"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "~> 2.15"
    }
  }
}

provider "kubernetes" {
  config_path = var.kubeconfig_path
}

provider "helm" {
  kubernetes {
    config_path = var.kubeconfig_path
  }
}

module "namespace" {
  source = "../../../../modules/kubernetes/namespace-rbac"

  namespace = var.namespace
  labels = {
    owner = "ai-platform"
  }
}

module "nginx" {
  source = "../../../../modules/kubernetes/helm-release"

  release_name  = "nginx"
  namespace     = module.namespace.namespace
  repository    = "https://charts.bitnami.com/bitnami"
  chart         = "nginx"
  chart_version = "18.1.5"
  values_yaml   = []
}
