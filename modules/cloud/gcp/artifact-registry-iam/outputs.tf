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

output "reader_members" {
  description = "The members granted roles/artifactregistry.reader on the repository."
  value       = [for m in google_artifact_registry_repository_iam_member.readers : m.member]
}

output "writer_members" {
  description = "The members granted roles/artifactregistry.writer on the repository."
  value       = [for m in google_artifact_registry_repository_iam_member.writers : m.member]
}

output "repository" {
  description = "The fully qualified repository these grants apply to, for use in an image reference."
  value       = "${var.location}-docker.pkg.dev/${var.project_id}/${var.repository_id}"
}
