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
  description = "The ID of the GCP project where Model Armor templates will be created."
  type        = string

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{4,28}[a-z0-9]$", var.project_id))
    error_message = "project_id must be a valid GCP project ID (6-30 characters, lowercase letters, digits and hyphens)."
  }
}

variable "location" {
  description = "Regional location for the Model Armor templates (e.g., europe-west4, us-central1)."
  type        = string
  default     = "europe-west4"
  nullable    = false
}

variable "labels" {
  description = "Resource labels applied to all provisioned Model Armor templates."
  type        = map(string)
  default     = {}
  nullable    = false
}

variable "templates" {
  description = "Map of Model Armor template configurations keyed by template_id."
  type = map(object({
    enable_pi_and_jailbreak = optional(bool, true)
    pi_confidence_level     = optional(string, "MEDIUM_AND_ABOVE")
    enable_malicious_uri    = optional(bool, true)
    enable_sdp_basic        = optional(bool, false)
    rai_filters = optional(list(object({
      filter_type      = string
      confidence_level = optional(string, "MEDIUM_AND_ABOVE")
    })), [])
  }))
  default  = {}
  nullable = false

  validation {
    condition = alltrue([
      for k, tpl in var.templates : contains(["LOW_AND_ABOVE", "MEDIUM_AND_ABOVE", "HIGH"], tpl.pi_confidence_level)
    ])
    error_message = "pi_confidence_level must be one of LOW_AND_ABOVE, MEDIUM_AND_ABOVE, or HIGH."
  }

  validation {
    condition = alltrue(flatten([
      for k, tpl in var.templates : [
        for rf in tpl.rai_filters : (
          contains(["DANGEROUS", "HARASSMENT", "HATE_SPEECH", "SEXUALLY_EXPLICIT", "CSAM"], rf.filter_type) &&
          contains(["LOW_AND_ABOVE", "MEDIUM_AND_ABOVE", "HIGH"], rf.confidence_level)
        )
      ]
    ]))
    error_message = "Each rai_filters entry must have a valid filter_type (DANGEROUS, HARASSMENT, HATE_SPEECH, SEXUALLY_EXPLICIT, CSAM) and confidence_level (LOW_AND_ABOVE, MEDIUM_AND_ABOVE, HIGH)."
  }
}
