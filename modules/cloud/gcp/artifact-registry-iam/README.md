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

## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.3 |
| <a name="requirement_google"></a> [google](#requirement\_google) | >= 5.26.0, < 8 |

## Providers

| Name | Version |
|------|---------|
| <a name="provider_google"></a> [google](#provider\_google) | >= 5.26.0, < 8 |

## Modules

No modules.

## Resources

| Name | Type |
|------|------|
| [google_artifact_registry_repository_iam_member.readers](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/artifact_registry_repository_iam_member) | resource |
| [google_artifact_registry_repository_iam_member.writers](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/artifact_registry_repository_iam_member) | resource |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_location"></a> [location](#input\_location) | The repository's location, e.g. europe-west3. A repository is regional; a wrong region is a repository that does not exist. | `string` | n/a | yes |
| <a name="input_members"></a> [members](#input\_members) | Members to grant, keyed by role. Only `readers` and `writers` are accepted, matching the<br/>shape `modules/cloud/gcp/artifact-registry` uses, so the two read the same way.<br/><br/>  members = {<br/>    readers = ["serviceAccount:service-123@serverless-robot-prod.iam.gserviceaccount.com"]<br/>  }<br/><br/>⚠ For a Cloud Run service pulling a cross-project image, the member is the Cloud Run SERVICE<br/>AGENT (`service-<PROJECT_NUMBER>@serverless-robot-prod.iam.gserviceaccount.com`), not the<br/>service's runtime service account. The runtime account never pulls the image; granting it<br/>instead leaves the deployment failing with exactly the same error. | `map(list(string))` | `{}` | no |
| <a name="input_project_id"></a> [project\_id](#input\_project\_id) | The project that OWNS the repository — not the project consuming it. For AGCO platform<br/>images that is the central registry project, which is a different project from the one this<br/>unit deploys into. Getting these the wrong way round produces a binding on a repository that<br/>does not exist, and the error names the repository rather than the project. | `string` | n/a | yes |
| <a name="input_repository_id"></a> [repository\_id](#input\_repository\_id) | The repository's short name, NOT the full path. For europe-west3-docker.pkg.dev/prj-c-ar-h2h8/ai-platform/... this is `ai-platform`. | `string` | n/a | yes |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_reader_members"></a> [reader\_members](#output\_reader\_members) | The members granted roles/artifactregistry.reader on the repository. |
| <a name="output_repository"></a> [repository](#output\_repository) | The fully qualified repository these grants apply to, for use in an image reference. |
| <a name="output_writer_members"></a> [writer\_members](#output\_writer\_members) | The members granted roles/artifactregistry.writer on the repository. |
