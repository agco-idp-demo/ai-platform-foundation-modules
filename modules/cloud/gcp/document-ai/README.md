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
module "document_ai" {
     source = "git::https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules.git//modules/cloud/gcp/document-ai?ref=<tag>"

     project_id             = "my-project"
     location               = "eu"
     env                    = "test"
     processor_display_name = "invoice-ocr"
     processor_type         = "OCR_PROCESSOR"
}

output "document_ai_processor_id" {
     value = module.document_ai.processor_id
}

output "document_ai_processor_name" {
     value = module.document_ai.processor_name
}
```

## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.3 |
| <a name="requirement_google"></a> [google](#requirement\_google) | >= 5.26.0, < 8 |
| <a name="requirement_random"></a> [random](#requirement\_random) | >= 3.0, < 4 |

## Providers

| Name | Version |
|------|---------|
| <a name="provider_google"></a> [google](#provider\_google) | >= 5.26.0, < 8 |
| <a name="provider_random"></a> [random](#provider\_random) | >= 3.0, < 4 |

## Modules

No modules.

## Resources

| Name | Type |
|------|------|
| [google_document_ai_processor.this](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/document_ai_processor) | resource |
| [random_string.processor_suffix](https://registry.terraform.io/providers/hashicorp/random/latest/docs/resources/string) | resource |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_env"></a> [env](#input\_env) | Environment suffix appended to the processor display name. Leave empty to omit it. | `string` | `""` | no |
| <a name="input_kms_key_name"></a> [kms\_key\_name](#input\_kms\_key\_name) | The KMS key used for CMEK encryption of the processor. Leave empty to use Google-managed encryption. | `string` | `""` | no |
| <a name="input_location"></a> [location](#input\_location) | The Document AI multi-region for the processor. Document AI only supports `eu` and `us`, not single regions such as europe-west3. | `string` | `"eu"` | no |
| <a name="input_processor_display_name"></a> [processor\_display\_name](#input\_processor\_display\_name) | The display name of the Document AI processor. | `string` | n/a | yes |
| <a name="input_processor_type"></a> [processor\_type](#input\_processor\_type) | The type of the Document AI processor. | `string` | n/a | yes |
| <a name="input_project_id"></a> [project\_id](#input\_project\_id) | The ID of the project in which to create the Document AI processor. | `string` | n/a | yes |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_processor_id"></a> [processor\_id](#output\_processor\_id) | The full Document AI processor path ID. |
| <a name="output_processor_name"></a> [processor\_name](#output\_processor\_name) | The resource name of the Document AI processor. |
