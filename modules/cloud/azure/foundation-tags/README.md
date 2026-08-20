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
| <a name="input_global_tags"></a> [global\_tags](#input\_global\_tags) | Tags applied to all resources. | `map(string)` | `{}` | no |
| <a name="input_required_keys"></a> [required\_keys](#input\_required\_keys) | Tag keys that must exist in merged tags. | `list(string)` | <pre>[<br/>  "owner",<br/>  "environment",<br/>  "cost_center"<br/>]</pre> | no |
| <a name="input_resource_tags"></a> [resource\_tags](#input\_resource\_tags) | Resource-specific tags that override global tags. | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_missing_required_keys"></a> [missing\_required\_keys](#output\_missing\_required\_keys) | Required keys missing from computed tags. |
| <a name="output_tags"></a> [tags](#output\_tags) | Computed Azure tags map. |
