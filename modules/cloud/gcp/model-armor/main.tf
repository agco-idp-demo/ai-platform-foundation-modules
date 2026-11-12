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

resource "google_model_armor_template" "templates" {
  for_each    = var.templates
  project     = var.project_id
  location    = var.location
  template_id = each.key
  labels      = var.labels

  filter_config {
    dynamic "pi_and_jailbreak_filter_settings" {
      for_each = each.value.enable_pi_and_jailbreak ? [1] : []
      content {
        filter_enforcement = "ENABLED"
        confidence_level   = each.value.pi_confidence_level
      }
    }

    dynamic "malicious_uri_filter_settings" {
      for_each = each.value.enable_malicious_uri ? [1] : []
      content {
        filter_enforcement = "ENABLED"
      }
    }

    dynamic "sdp_settings" {
      for_each = each.value.enable_sdp_basic ? [1] : []
      content {
        basic_config {
          filter_enforcement = "ENABLED"
        }
      }
    }

    dynamic "rai_settings" {
      for_each = length(each.value.rai_filters) > 0 ? [1] : []
      content {
        dynamic "rai_filters" {
          for_each = each.value.rai_filters
          content {
            filter_type      = rai_filters.value.filter_type
            confidence_level = rai_filters.value.confidence_level
          }
        }
      }
    }
  }
}
