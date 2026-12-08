Copyright 2022 Google LLC

Licensed under the Apache License, Version 2.0 (the "License");
you may not use this file except in compliance with the License.
You may obtain a copy of the License at

     http://www.apache.org/licenses/LICENSE-2.0

Unless required by applicable law or agreed to in writing, software
distributed under the License is distributed on an "AS IS" BASIS,
WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
See the License for the specific language governing permissions and
limitations under the License.

## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.3 |
| <a name="requirement_google"></a> [google](#requirement\_google) | >= 4.83.0, < 9 |
| <a name="requirement_google-beta"></a> [google-beta](#requirement\_google-beta) | >= 4.83.0, < 9 |

## Providers

| Name | Version |
|------|---------|
| <a name="provider_google"></a> [google](#provider\_google) | >= 4.83.0, < 9 |
| <a name="provider_google-beta"></a> [google-beta](#provider\_google-beta) | >= 4.83.0, < 9 |

## Modules

No modules.

## Resources

| Name | Type |
|------|------|
| [google-beta_google_project_service_identity.secretmanager_identity](https://registry.terraform.io/providers/hashicorp/google-beta/latest/docs/resources/google_project_service_identity) | resource |
| [google_kms_crypto_key_iam_member.sm_sa_encrypter_decrypter](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/kms_crypto_key_iam_member) | resource |
| [google_pubsub_topic_iam_member.sm_sa_publisher](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/pubsub_topic_iam_member) | resource |
| [google_secret_manager_secret.secrets](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/secret_manager_secret) | resource |
| [google_secret_manager_secret_iam_binding.binding](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/secret_manager_secret_iam_binding) | resource |
| [google_secret_manager_secret_version.secret-version](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/secret_manager_secret_version) | resource |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_add_kms_permissions"></a> [add\_kms\_permissions](#input\_add\_kms\_permissions) | The list of the crypto keys to give secret manager access to | `list(string)` | `[]` | no |
| <a name="input_add_pubsub_permissions"></a> [add\_pubsub\_permissions](#input\_add\_pubsub\_permissions) | The list of the pubsub topics to give secret manager access to | `list(string)` | `[]` | no |
| <a name="input_automatic_replication"></a> [automatic\_replication](#input\_automatic\_replication) | Automatic replication parameters that will be used for defined secrets. If not provided, the secret will be automatically replicated using Google-managed key without any restrictions. | `map(object({ kms_key_name = string }))` | `{}` | no |
| <a name="input_labels"></a> [labels](#input\_labels) | labels to be added for the defined secrets | `map(map(string))` | `{}` | no |
| <a name="input_project_id"></a> [project\_id](#input\_project\_id) | The project ID to manage the Secret Manager resources | `string` | n/a | yes |
| <a name="input_secret_accessors_list"></a> [secret\_accessors\_list](#input\_secret\_accessors\_list) | The list of the members to allow accessing secrets | `list(string)` | `[]` | no |
| <a name="input_secrets"></a> [secrets](#input\_secrets) | The list of the secrets | <pre>list(object({<br/>    name : string,<br/>    secret_data : optional(string),<br/>    next_rotation_time : optional(string),<br/>    rotation_period : optional(string),<br/>    create_version : optional(bool, true)<br/>  }))</pre> | `[]` | no |
| <a name="input_topics"></a> [topics](#input\_topics) | topics that will be used for defined secrets | `map(list(object({ name = string })))` | `{}` | no |
| <a name="input_user_managed_replication"></a> [user\_managed\_replication](#input\_user\_managed\_replication) | Replication parameters that will be used for defined secrets | `map(list(object({ location = string, kms_key_name = string })))` | `{}` | no |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_secret_names"></a> [secret\_names](#output\_secret\_names) | The name list of Secrets |
| <a name="output_secret_versions"></a> [secret\_versions](#output\_secret\_versions) | The name list of Secret Versions |
