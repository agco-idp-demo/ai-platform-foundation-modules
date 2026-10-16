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

output "cache_config_id" {
  description = "The ID of the Vertex AI cache configuration (projects/{project}/cacheConfig)."
  value       = google_vertex_ai_cache_config.this.id
}

output "project_id" {
  description = "The ID of the project whose cache configuration is managed."
  value       = var.project_id
}

output "genai_cache_disabled" {
  description = "Whether Vertex AI GenAI caching is disabled for the project."
  value       = google_vertex_ai_cache_config.this.disable_cache
}
