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
  description = "The ID of the project in which to create the Document AI processor."
  type        = string
}

variable "location" {
  description = "The Document AI multi-region for the processor. Document AI only supports `eu` and `us`, not single regions such as europe-west3."
  type        = string
  default     = "eu"

  validation {
    condition     = contains(["eu", "us"], var.location)
    error_message = "location must be eu or us."
  }
}

variable "env" {
  description = "Environment suffix appended to the processor display name. Leave empty to omit it."
  type        = string
  default     = ""

  validation {
    condition     = var.env == "" || contains(["sbx", "test", "stg", "prd"], var.env)
    error_message = "The environment must be one of: sbx, test, stg, prd."
  }
}

variable "processor_display_name" {
  description = "The display name of the Document AI processor."
  type        = string
}

variable "processor_type" {
  description = "The type of the Document AI processor."
  type        = string
}

variable "kms_key_name" {
  description = "The KMS key used for CMEK encryption of the processor. Leave empty to use Google-managed encryption."
  type        = string
  default     = ""
}

