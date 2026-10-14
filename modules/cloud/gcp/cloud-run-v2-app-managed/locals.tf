/**
 * Copyright 2024 Google LLC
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

locals {
  service_account = (
    var.service_account != null
    ? var.service_account
    : (
      var.create_service_account
      ? google_service_account.sa[0].email
      : null
    )
  )
  create_service_account         = var.create_service_account ? var.service_account == null : false
  enable_default_service_account = !local.create_service_account && var.service_account == null
  enable_iap                     = length(var.iap_members) > 0

  service_account_prefix = substr("${var.service_name}-${var.location}", 0, 27)

  service_account_output = local.create_service_account ? {
    id     = google_service_account.sa[0].account_id,
    email  = google_service_account.sa[0].email,
    member = google_service_account.sa[0].member
    } : var.service_account == null ? {
    id     = data.google_compute_default_service_account.default[0].name,
    email  = data.google_compute_default_service_account.default[0].email,
    member = data.google_compute_default_service_account.default[0].member
    } : {
    id     = split("@", var.service_account)[0],
    email  = var.service_account,
    member = "serviceAccount:${var.service_account}"
  }

  service_account_project_roles = local.create_service_account ? distinct(concat(
    var.service_account_project_roles,
    var.enable_prometheus_sidecar ? ["roles/monitoring.metricWriter"] : []
  )) : []

  ingress_container = try(
    [for container in var.containers : container if length(try(container.ports, {})) > 0][0],
    null
  )
  prometheus_sidecar_container = [{
    container_name  = "collector"
    container_image = "us-docker.pkg.dev/cloud-ops-agents-artifacts/cloud-run-gmp-sidecar/cloud-run-gmp-sidecar:1.8.0"
    # Set default values for the sidecar container
    ports                = {}
    working_dir          = null
    depends_on_container = try(local.ingress_container.container_name, null) != null ? [local.ingress_container.container_name] : []
    container_args       = null
    container_command    = null
    env_vars             = {}
    env_secret_vars      = {}
    volume_mounts        = []
    resources = {
      cpu_idle          = true
      startup_cpu_boost = false
      limits            = {}
    }
    startup_probe  = []
    liveness_probe = []
  }]
}
