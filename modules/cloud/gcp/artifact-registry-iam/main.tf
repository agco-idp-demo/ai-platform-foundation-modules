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

# ---------------------------------------------------------------------------------------------------------------------
# Grant access to an Artifact Registry repository this configuration does NOT own.
#
# ⚠ WHY THIS IS NOT `modules/cloud/gcp/artifact-registry`. That module creates a repository and
# derives its IAM members from the resource it created. It has no "manage access only" mode, and
# giving it one means putting `count` on `google_artifact_registry_repository.repo` — which
# renames the address to `...repo[0]` and forces a state migration on every unit already using
# it, including the live `artifact-registry/agco-agentops-platform-repo` in sandbox. A state
# migration on a live registry is not a fair price for an IAM binding.
#
# The case this exists for: AGCO keeps platform images in the CENTRAL registry project
# (`prj-c-ar-h2h8`), and consumers live elsewhere. A GKE cluster reads it through its node
# service account, which is already granted. A Cloud Run service does NOT — Cloud Run pulls with
# its own service agent, `service-<PROJECT_NUMBER>@serverless-robot-prod.iam.gserviceaccount.com`,
# and that agent has no access to another project by default. Deploying a Cloud Run service from
# the central registry fails at revision creation with an image-pull error that names the image
# and not the identity, which is a slow thing to diagnose.
#
# Google's own guidance is to grant at the repository, not the project:
# "For stronger security, grant access to the Artifact Registry repository that contains your
# container images" (cloud.google.com/run/docs/deploying#other-projects). That is the only shape
# this module offers.
#
# Bindings are ADDITIVE (`_iam_member`). An authoritative policy on a registry several teams
# share would delete their bindings, and the central registry has more than a dozen.
# ---------------------------------------------------------------------------------------------------------------------

locals {
  readers = try(var.members["readers"], [])
  writers = try(var.members["writers"], [])
}

resource "google_artifact_registry_repository_iam_member" "readers" {
  for_each = toset(local.readers)

  # These three name a repository that already exists, so nothing here depends on a resource in
  # this module. The identity running the apply needs permission in THAT project — for the
  # central registry, `roles/artifactregistry.admin`, which each environment's Terraform service
  # account already holds.
  project    = var.project_id
  location   = var.location
  repository = var.repository_id

  role   = "roles/artifactregistry.reader"
  member = each.value
}

resource "google_artifact_registry_repository_iam_member" "writers" {
  for_each = toset(local.writers)

  project    = var.project_id
  location   = var.location
  repository = var.repository_id

  role   = "roles/artifactregistry.writer"
  member = each.value
}
