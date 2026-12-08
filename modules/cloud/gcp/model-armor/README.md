Copyright 2026 AGCO

Licensed under the Apache License, Version 2.0 (the "License");
you may not use this file except in compliance with the License.
You may obtain a copy of the License at

     http://www.apache.org/licenses/LICENSE-2.0

Unless required by applicable law or agreed to in writing, software
distributed under the License is distributed on an "AS IS" BASIS,
WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
See the License for the specific language governing permissions and
limitations under the License.

## Usage

```hcl
module "model_armor" {
  source = "git::https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules.git//modules/cloud/gcp/model-armor?ref=<tag>"

  project_id = "my-project"
  location   = "europe-west4"

  templates = {
    "agco-agentops-input" = {
      enable_pi_and_jailbreak = true
      pi_confidence_level     = "MEDIUM_AND_ABOVE"
      enable_malicious_uri    = true
      enable_sdp_basic        = false
      rai_filters = [
        { filter_type = "DANGEROUS", confidence_level = "MEDIUM_AND_ABOVE" },
        { filter_type = "HARASSMENT", confidence_level = "MEDIUM_AND_ABOVE" },
        { filter_type = "HATE_SPEECH", confidence_level = "MEDIUM_AND_ABOVE" },
        { filter_type = "SEXUALLY_EXPLICIT", confidence_level = "MEDIUM_AND_ABOVE" },
      ]
    }
  }
}
```

## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.3 |
| <a name="requirement_google"></a> [google](#requirement\_google) | >= 6.14, < 9.0 |

## Providers

| Name | Version |
|------|---------|
| <a name="provider_google"></a> [google](#provider\_google) | >= 6.14, < 9.0 |

## Modules

No modules.

## Resources

| Name | Type |
|------|------|
| [google_model_armor_template.templates](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/model_armor_template) | resource |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_labels"></a> [labels](#input\_labels) | Resource labels applied to all provisioned Model Armor templates. | `map(string)` | `{}` | no |
| <a name="input_location"></a> [location](#input\_location) | Regional location for the Model Armor templates (e.g., europe-west4, us-central1). | `string` | `"europe-west4"` | no |
| <a name="input_project_id"></a> [project\_id](#input\_project\_id) | The ID of the GCP project where Model Armor templates will be created. | `string` | n/a | yes |
| <a name="input_templates"></a> [templates](#input\_templates) | Map of Model Armor template configurations keyed by template_id. | `map(object({...}))` | `{}` | no |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_location"></a> [location](#output\_location) | The regional location of the Model Armor templates. |
| <a name="output_project_id"></a> [project\_id](#output\_project\_id) | The GCP project ID where the Model Armor templates are provisioned. |
| <a name="output_template_ids"></a> [template\_ids](#output\_template\_ids) | Map of template keys to their fully qualified Terraform resource IDs. |
| <a name="output_template_names"></a> [template\_names](#output\_template\_names) | Map of template keys to their canonical resource names (projects/{project}/locations/{location}/templates/{template_id}). |
