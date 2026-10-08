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

module "document_ai" {
  source  = "GoogleCloudPlatform/document-ai/google"
  version = "0.0.1"

  project_id             = var.project_id
  processor_location     = var.location
  processor_display_name = local.processor_display_name
  processor_type         = var.processor_type
  kms_key_name           = var.kms_key_name == "" ? null : var.kms_key_name
}
