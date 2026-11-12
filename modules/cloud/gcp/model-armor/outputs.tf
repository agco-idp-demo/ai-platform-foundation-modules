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

output "project_id" {
  description = "The GCP project ID where the Model Armor templates are provisioned."
  value       = var.project_id
}

output "location" {
  description = "The regional location of the Model Armor templates."
  value       = var.location
}

output "template_ids" {
  description = "Map of template keys to their fully qualified Terraform resource IDs."
  value       = { for k, v in google_model_armor_template.templates : k => v.id }
}

output "template_names" {
  description = "Map of template keys to their canonical resource names (projects/{project}/locations/{location}/templates/{template_id})."
  value       = { for k, v in google_model_armor_template.templates : k => v.name }
}
