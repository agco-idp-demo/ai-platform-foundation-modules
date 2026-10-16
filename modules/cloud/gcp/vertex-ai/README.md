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
module "vertex_ai" {
     source = "git::https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules.git//modules/cloud/gcp/vertex-ai?ref=<tag>"

     project_id = "my-project"
}

output "vertex_ai_genai_cache_disabled" {
     value = module.vertex_ai.genai_cache_disabled
}
```

## Notes

- **Why it exists:** Vertex AI caches GenAI inputs for up to 24h by default. This conflicts with zero-data retention (ZDR), so the cache is disabled by default on every project that receives Vizion drawings.
- **Destroy does not re-enable caching:** destroying the resource, or setting `count = 0` on the module, only removes it from state. The GCP setting stays as it was.
- **IAM:** the applying identity needs `aiplatform.cacheConfigs.update`, included in `roles/aiplatform.admin`.

## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.3 |
| <a name="requirement_google"></a> [google](#requirement\_google) | >= 7.6.0, < 8 |

## Providers

| Name | Version |
|------|---------|
| <a name="provider_google"></a> [google](#provider\_google) | >= 7.6.0, < 8 |

## Modules

No modules.

## Resources

| Name | Type |
|------|------|
| [google_vertex_ai_cache_config.this](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/vertex_ai_cache_config) | resource |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_disable_cache"></a> [disable\_cache](#input\_disable\_cache) | Whether to disable Vertex AI GenAI caching for the project. true disables caching. | `bool` | `true` | no |
| <a name="input_project_id"></a> [project\_id](#input\_project\_id) | The ID of the project whose Vertex AI GenAI cache configuration is managed. | `string` | n/a | yes |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_cache_config_id"></a> [cache\_config\_id](#output\_cache\_config\_id) | The ID of the Vertex AI cache configuration (projects/{project}/cacheConfig). |
| <a name="output_genai_cache_disabled"></a> [genai\_cache\_disabled](#output\_genai\_cache\_disabled) | Whether Vertex AI GenAI caching is disabled for the project. |
| <a name="output_project_id"></a> [project\_id](#output\_project\_id) | The ID of the project whose cache configuration is managed. |
