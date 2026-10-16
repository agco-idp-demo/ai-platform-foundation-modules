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

resource "random_string" "processor_suffix" {
  length  = 4
  upper   = false
  special = false
  numeric = false
}

locals {
  processor_display_name = join("-", compact([var.processor_display_name, var.env, random_string.processor_suffix.result]))
}

# The processor used to live in the GoogleCloudPlatform/document-ai/google registry
# module (capped at google < 7). Moving it keeps the existing processors in state
# instead of destroying and recreating them.
moved {
  from = module.document_ai.google_document_ai_processor.processor
  to   = google_document_ai_processor.this
}

resource "google_document_ai_processor" "this" {
  project      = var.project_id
  location     = var.location
  display_name = local.processor_display_name
  type         = var.processor_type
  kms_key_name = var.kms_key_name == "" ? null : var.kms_key_name
}
