/**
 * Copyright 2026 AGCO
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *      http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */

variable "project_id" {
  description = <<-EOT
    The project that OWNS the repository — not the project consuming it. For AGCO platform
    images that is the central registry project, which is a different project from the one this
    unit deploys into. Getting these the wrong way round produces a binding on a repository that
    does not exist, and the error names the repository rather than the project.
  EOT
  type        = string
}

variable "location" {
  description = "The repository's location, e.g. europe-west3. A repository is regional; a wrong region is a repository that does not exist."
  type        = string
}

variable "repository_id" {
  description = "The repository's short name, NOT the full path. For europe-west3-docker.pkg.dev/prj-c-ar-h2h8/ai-platform/... this is `ai-platform`."
  type        = string

  validation {
    condition     = !strcontains(var.repository_id, "/")
    error_message = "repository_id is the repository's short name and cannot contain '/'. For europe-west3-docker.pkg.dev/<project>/<repository>/<image>, pass only <repository>."
  }
}

variable "members" {
  description = <<-EOT
    Members to grant, keyed by role. Only `readers` and `writers` are accepted, matching the
    shape `modules/cloud/gcp/artifact-registry` uses, so the two read the same way.

      members = {
        readers = ["serviceAccount:service-123@serverless-robot-prod.iam.gserviceaccount.com"]
      }

    ⚠ For a Cloud Run service pulling a cross-project image, the member is the Cloud Run SERVICE
    AGENT (`service-<PROJECT_NUMBER>@serverless-robot-prod.iam.gserviceaccount.com`), not the
    service's runtime service account. The runtime account never pulls the image; granting it
    instead leaves the deployment failing with exactly the same error.
  EOT
  type        = map(list(string))
  default     = {}

  validation {
    condition     = alltrue([for key in keys(var.members) : contains(["readers", "writers"], key)])
    error_message = "The supported keys are readers and writers."
  }

  validation {
    condition     = alltrue(flatten([for _, ms in var.members : [for m in ms : strcontains(m, ":")]]))
    error_message = "Each member must carry its principal type, e.g. serviceAccount:..., user:..., group:... or domain:...  A bare email is rejected by the API with a message that does not say so."
  }
}
