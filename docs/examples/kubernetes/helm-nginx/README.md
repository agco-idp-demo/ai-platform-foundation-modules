# Helm Nginx Example

This example deploys a namespace and then installs the Bitnami nginx chart with the reusable Kubernetes modules.

## Usage

```bash
terraform init
terraform plan -var='kubeconfig_path=~/.kube/config'
terraform apply -var='kubeconfig_path=~/.kube/config'
```
