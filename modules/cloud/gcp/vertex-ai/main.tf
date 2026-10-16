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

# Vertex AI caches GenAI inputs for 24h by default, which conflicts with zero-data
# retention. Destroying this resource only drops it from state; the GCP setting is left as is.
resource "google_vertex_ai_cache_config" "this" {
  project       = var.project_id
  disable_cache = var.disable_cache
}
