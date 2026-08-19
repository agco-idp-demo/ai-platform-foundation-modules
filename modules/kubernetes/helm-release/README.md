## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.9.0 |
| <a name="requirement_helm"></a> [helm](#requirement\_helm) | ~> 2.15 |

## Providers

| Name | Version |
|------|---------|
| <a name="provider_helm"></a> [helm](#provider\_helm) | ~> 2.15 |

## Modules

No modules.

## Resources

| Name | Type |
|------|------|
| [helm_release.this](https://registry.terraform.io/providers/hashicorp/helm/latest/docs/resources/release) | resource |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_atomic"></a> [atomic](#input\_atomic) | If true, process rolls back changes on failed install/upgrade. | `bool` | `true` | no |
| <a name="input_chart"></a> [chart](#input\_chart) | Helm chart name. | `string` | n/a | yes |
| <a name="input_chart_version"></a> [chart\_version](#input\_chart\_version) | Pinned chart version. | `string` | n/a | yes |
| <a name="input_cleanup_on_fail"></a> [cleanup\_on\_fail](#input\_cleanup\_on\_fail) | Allow deletion of new resources on failed release. | `bool` | `true` | no |
| <a name="input_create"></a> [create](#input\_create) | Controls whether the Helm release is created. | `bool` | `true` | no |
| <a name="input_namespace"></a> [namespace](#input\_namespace) | Kubernetes namespace for the release. | `string` | n/a | yes |
| <a name="input_release_name"></a> [release\_name](#input\_release\_name) | Helm release name. | `string` | n/a | yes |
| <a name="input_repository"></a> [repository](#input\_repository) | Helm chart repository URL. | `string` | n/a | yes |
| <a name="input_timeout_seconds"></a> [timeout\_seconds](#input\_timeout\_seconds) | Time in seconds to wait for any individual kubernetes operation. | `number` | `600` | no |
| <a name="input_values_yaml"></a> [values\_yaml](#input\_values\_yaml) | List of YAML values documents passed to helm release. | `list(string)` | `[]` | no |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_chart"></a> [chart](#output\_chart) | Helm chart details. |
| <a name="output_namespace"></a> [namespace](#output\_namespace) | Helm release namespace. |
| <a name="output_release_name"></a> [release\_name](#output\_release\_name) | Helm release name. |
