## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.9.0 |

## Providers

No providers.

## Modules

No modules.

## Resources

No resources.

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_global_labels"></a> [global\_labels](#input\_global\_labels) | Labels applied to all resources. | `map(string)` | `{}` | no |
| <a name="input_required_keys"></a> [required\_keys](#input\_required\_keys) | Label keys that must exist in merged labels. | `list(string)` | <pre>[<br/>  "owner",<br/>  "environment",<br/>  "cost_center"<br/>]</pre> | no |
| <a name="input_resource_labels"></a> [resource\_labels](#input\_resource\_labels) | Resource-specific labels that override global labels. | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_labels"></a> [labels](#output\_labels) | Computed GCP labels map. |
| <a name="output_missing_required_keys"></a> [missing\_required\_keys](#output\_missing\_required\_keys) | Required keys missing from computed labels. |
