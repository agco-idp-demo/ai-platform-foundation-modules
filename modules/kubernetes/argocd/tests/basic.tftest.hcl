mock_provider "helm" {}
mock_provider "kubernetes" {}
mock_provider "google" {}

variables {
  project     = "test-project"
  environment = "test"
}

run "every_component_has_resource_requests" {
  command = plan

  assert {
    condition = alltrue([
      for c in ["controller", "server", "repoServer", "applicationSet"] :
      try(yamldecode(output.values_yaml_effective)[c].resources.requests.cpu, null) != null &&
      try(yamldecode(output.values_yaml_effective)[c].resources.requests.memory, null) != null &&
      try(yamldecode(output.values_yaml_effective)[c].resources.limits.memory, null) != null
    ])
    error_message = "Every component needs cpu/memory requests and a memory limit, or the HA HPA has no denominator and GOMEMLIMIT has nothing to size against."
  }

  assert {
    condition = (
      try(yamldecode(output.values_yaml_effective).repoServer.resources.requests["ephemeral-storage"], null) != null &&
      try(yamldecode(output.values_yaml_effective).repoServer.resources.limits["ephemeral-storage"], null) != null &&
      try(yamldecode(output.values_yaml_effective).repoServer.emptyDir.sizeLimit, null) == "8Gi"
    )
    error_message = "repo-server must request and limit ephemeral-storage and cap its emptyDir."
  }

  assert {
    condition = alltrue([
      try(yamldecode(output.values_yaml_effective)["redis-ha"].init.resources.requests.cpu, null) != null,
      try(yamldecode(output.values_yaml_effective)["redis-ha"].splitBrainDetection.resources.requests.cpu, null) != null,
      try(yamldecode(output.values_yaml_effective)["redis-ha"].haproxy.init.resources.requests.cpu, null) != null,
      try(yamldecode(output.values_yaml_effective).redisSecretInit.resources.requests.cpu, null) != null,
    ])
    error_message = "The redis-ha init/split-brain containers and the redis-secret-init hook Job all need requests; none is reachable from a component block."
  }
}

run "gomemlimit_reaches_every_go_component" {
  command = plan

  assert {
    condition = alltrue([
      for c in ["controller", "server", "repoServer"] :
      contains([for e in try(yamldecode(output.values_yaml_effective)[c].env, []) : e.name], "GOMEMLIMIT")
    ])
    error_message = "GOMEMLIMIT must be delivered via <component>.env — the chart has no value for it."
  }

  assert {
    condition     = contains([for e in try(yamldecode(output.values_yaml_effective).applicationSet.extraEnv, []) : e.name], "GOMEMLIMIT")
    error_message = "applicationSet uses extraEnv, not env. Setting applicationSet.env is silently ignored by the chart."
  }

  assert {
    condition     = contains([for e in yamldecode(output.values_yaml_effective).repoServer.env : e.name], "ARGOCD_EXEC_TIMEOUT")
    error_message = "ARGOCD_EXEC_TIMEOUT must be a repo-server env var; argocd-cm has no exec.timeout key."
  }

  assert {
    condition     = try(yamldecode(output.values_yaml_effective).configs.cm["exec.timeout"], null) == null
    error_message = "exec.timeout is not a real argocd-cm key and must not be emitted."
  }
}

run "replica_env_vars_track_the_replica_counts" {
  command = plan

  variables {
    replicas = { controller = 2, server_min = 3 }
  }

  assert {
    condition = one([
      for e in yamldecode(output.values_yaml_effective).controller.env :
      e.value if e.name == "ARGOCD_CONTROLLER_REPLICAS"
    ]) == "2"
    error_message = "ARGOCD_CONTROLLER_REPLICAS must match controller.replicas."
  }

  assert {
    condition = one([
      for e in yamldecode(output.values_yaml_effective).server.env :
      e.value if e.name == "ARGOCD_API_SERVER_REPLICAS"
    ]) == "3"
    error_message = "ARGOCD_API_SERVER_REPLICAS must match the server replica floor."
  }

  assert {
    condition = one([
      for e in yamldecode(output.values_yaml_effective).controller.env :
      e.value if e.name == "ARGOCD_APPLICATION_TREE_SHARD_SIZE"
    ]) == "100"
    error_message = "ARGOCD_APPLICATION_TREE_SHARD_SIZE should be 100, not the upstream default of 0."
  }

  assert {
    condition     = yamldecode(output.values_yaml_effective).controller.pdb.enabled == true
    error_message = "A multi-replica controller should carry a PDB."
  }
}

run "single_replica_controller_gets_no_pdb" {
  command = plan

  assert {
    condition     = yamldecode(output.values_yaml_effective).controller.pdb.enabled == false
    error_message = "A PDB on the single-replica controller blocks node drains."
  }
}

run "hardening_params_are_set" {
  command = plan

  assert {
    condition = (
      yamldecode(output.values_yaml_effective).configs.params["server.tls.minversion"] == "1.2" &&
      yamldecode(output.values_yaml_effective).configs.params["reposerver.tls.minversion"] == "1.2"
    )
    error_message = "Both TLS listeners must enforce a 1.2 floor."
  }

  assert {
    condition     = yamldecode(output.values_yaml_effective).configs.params["reposerver.max.combined.directory.manifests.size"] == "10M"
    error_message = "max.combined.directory.manifests.size is a DoS control against oversized directory apps, not just tuning."
  }

  assert {
    condition = alltrue([
      for k in ["server.profile.enabled", "controller.profile.enabled", "reposerver.profile.enabled"] :
      yamldecode(output.values_yaml_effective).configs.params[k] == "false"
    ])
    error_message = "pprof profiling endpoints must stay off."
  }

  assert {
    condition = (
      yamldecode(output.values_yaml_effective).configs.cm["exec.enabled"] == "false" &&
      yamldecode(output.values_yaml_effective).configs.cm["users.anonymous.enabled"] == "false"
    )
    error_message = "Pod exec through the browser and anonymous access must both be off."
  }

  assert {
    condition = (
      yamldecode(output.values_yaml_effective).global.networkPolicy.create == true &&
      yamldecode(output.values_yaml_effective).global.networkPolicy.defaultDenyIngress == true
    )
    error_message = "Default-deny ingress must be on; the chart's own server policy is allow-all so health probes still pass."
  }
}

run "rbac_default_policy_is_empty" {
  command = plan

  assert {
    condition     = yamldecode(output.values_yaml_effective).configs.rbac["policy.default"] == ""
    error_message = "policy.default must be \"\", not role:readonly — default access cannot be denied afterwards."
  }

  assert {
    condition     = yamldecode(output.values_yaml_effective).configs.rbac.scopes == "[groups]"
    error_message = "RBAC must resolve on the groups claim."
  }

  assert {
    condition     = !can(regex("(?m)^\\s*g,", yamldecode(output.values_yaml_effective).configs.rbac["policy.csv"]))
    error_message = "The default policy must ship role definitions only. Group bindings need real Entra object IDs and belong to the caller."
  }
}

run "crds_are_kept_and_server_side_applied" {
  command = plan

  assert {
    condition = (
      yamldecode(output.values_yaml_effective).crds.install == true &&
      yamldecode(output.values_yaml_effective).crds.keep == true &&
      yamldecode(output.values_yaml_effective).crds.annotations["argocd.argoproj.io/sync-options"] == "ServerSideApply=true"
    )
    error_message = "CRDs must be installed, kept, and server-side applied — client-side apply hits the 262KB annotation limit on the ApplicationSet CRD."
  }
}

run "metrics_never_use_servicemonitor" {
  command = plan

  assert {
    condition = alltrue([
      for c in ["controller", "server", "repoServer", "applicationSet"] :
      yamldecode(output.values_yaml_effective)[c].metrics.enabled == true &&
      yamldecode(output.values_yaml_effective)[c].metrics.serviceMonitor.enabled == false
    ])
    error_message = "metrics on, serviceMonitor off: there is no ServiceMonitor CRD on these clusters, so one would be an object nothing watches."
  }

  assert {
    condition     = yamldecode(output.values_yaml_effective).global.logging.format == "json"
    error_message = "Logs must be structured, or Cloud Logging stores each line as one opaque textPayload."
  }
}

run "dex_and_notifications_are_off" {
  command = plan

  assert {
    condition = (
      yamldecode(output.values_yaml_effective).dex.enabled == false &&
      yamldecode(output.values_yaml_effective).notifications.enabled == false
    )
    error_message = "dex and notifications default to TRUE in this chart and must be explicitly disabled."
  }
}

run "zone_spread_is_soft_everywhere" {
  command = plan

  assert {
    condition = (
      yamldecode(output.values_yaml_effective).global.topologySpreadConstraints[0].topologyKey == "topology.kubernetes.io/zone" &&
      yamldecode(output.values_yaml_effective).global.topologySpreadConstraints[0].whenUnsatisfiable == "ScheduleAnyway"
    )
    error_message = "Zone spread must be present and ScheduleAnyway."
  }

  assert {
    condition = (
      yamldecode(output.values_yaml_effective)["redis-ha"].topologySpreadConstraints.enabled == true &&
      yamldecode(output.values_yaml_effective)["redis-ha"].topologySpreadConstraints.whenUnsatisfiable == "ScheduleAnyway"
    )
    error_message = "redis-ha needs its own zone spread; global values do not reach a subchart."
  }
}

run "ha_sets_every_disruption_budget" {
  command = plan

  variables {
    high_availability = true
  }

  assert {
    condition     = yamldecode(output.values_yaml_effective)["redis-ha"].enabled == true
    error_message = "HA must enable the redis-ha subchart."
  }

  assert {
    condition = (
      yamldecode(output.values_yaml_effective)["redis-ha"].podDisruptionBudget.maxUnavailable == 1 &&
      yamldecode(output.values_yaml_effective)["redis-ha"].haproxy.podDisruptionBudget.maxUnavailable == 1
    )
    error_message = "Both redis-ha PDBs must be set — the subchart carries its own two and they are empty by default."
  }

  assert {
    condition = (
      yamldecode(output.values_yaml_effective).server.pdb.enabled == true &&
      yamldecode(output.values_yaml_effective).repoServer.pdb.enabled == true &&
      yamldecode(output.values_yaml_effective).applicationSet.pdb.enabled == true
    )
    error_message = "Every multi-replica component must carry a PDB."
  }

  assert {
    condition     = yamldecode(output.values_yaml_effective).configs.params["applicationsetcontroller.enable.leader.election"] == "true"
    error_message = "applicationSet runs 2 replicas in HA, which requires leader election."
  }

  assert {
    condition = (
      yamldecode(output.values_yaml_effective).server.autoscaling.enabled == true &&
      yamldecode(output.values_yaml_effective).repoServer.autoscaling.enabled == true
    )
    error_message = "HA must autoscale server and repo-server."
  }
}

run "the_redis_ha_subchart_gets_the_scheduling_rules" {
  command = plan

  variables {
    high_availability = true
    node_selector     = { node_role = "platform" }
    tolerations       = [{ key = "workload", operator = "Equal", value = "platform", effect = "NoSchedule" }]
  }

  # The subchart reads .Values.tolerations, which resolves inside the subchart, NOT
  # global.tolerations. Without these the redis and haproxy pods stay Pending on a tainted pool
  # while the parent chart's own components schedule fine, so the install half-succeeds and then
  # times out. This is the second subchart gap to cause an outage; the first was NetworkPolicies.
  # Compared field by field: a yamlencode/yamldecode round trip drops unset optional attributes,
  # so the decoded object is not deep-equal to var.tolerations.
  assert {
    condition = (
      yamldecode(output.values_yaml_effective)["redis-ha"].nodeSelector["node_role"] == "platform" &&
      yamldecode(output.values_yaml_effective)["redis-ha"].tolerations[0]["key"] == "workload" &&
      yamldecode(output.values_yaml_effective)["redis-ha"].tolerations[0]["effect"] == "NoSchedule"
    )
    error_message = "redis-ha must receive tolerations and nodeSelector; it does not inherit them from global."
  }

  assert {
    condition = (
      yamldecode(output.values_yaml_effective)["redis-ha"].haproxy.nodeSelector["node_role"] == "platform" &&
      yamldecode(output.values_yaml_effective)["redis-ha"].haproxy.tolerations[0]["key"] == "workload" &&
      yamldecode(output.values_yaml_effective)["redis-ha"].haproxy.tolerations[0]["effect"] == "NoSchedule"
    )
    error_message = "redis-ha.haproxy must receive tolerations and nodeSelector."
  }
}

run "non_ha_drops_redis_ha_and_leader_election" {
  command = plan

  variables {
    high_availability = false
  }

  assert {
    condition = (
      yamldecode(output.values_yaml_effective)["redis-ha"].enabled == false &&
      yamldecode(output.values_yaml_effective).redis.enabled == true
    )
    error_message = "Non-HA must disable redis-ha and fall back to the bundled single redis."
  }

  assert {
    condition     = try(yamldecode(output.values_yaml_effective).configs.params["applicationsetcontroller.enable.leader.election"], null) == null
    error_message = "Leader election is meaningless at one applicationSet replica and must not be emitted."
  }

  assert {
    condition = (
      yamldecode(output.values_yaml_effective).server.autoscaling.enabled == false &&
      yamldecode(output.values_yaml_effective).server.replicas == 1 &&
      yamldecode(output.values_yaml_effective).applicationSet.pdb.enabled == false
    )
    error_message = "Non-HA must run one replica per component with no HPA and no PDB."
  }
}

run "ingress_disabled_creates_no_frontend" {
  command = plan

  assert {
    condition = (
      length(google_compute_global_address.argocd) == 0 &&
      length(google_compute_managed_ssl_certificate.argocd) == 0
    )
    error_message = "No frontend resources may be created when ingress is disabled."
  }

  assert {
    condition = (
      yamldecode(output.values_yaml_effective).server.ingress.enabled == false &&
      length(yamldecode(output.values_yaml_effective).server.service.annotations) == 0
    )
    error_message = "The NEG and backend-config annotations are meaningless without an Ingress."
  }

  assert {
    condition     = output.url == null
    error_message = "There is no URL without an ingress."
  }
}

run "service_name_survives_a_custom_backend_config" {
  command = plan

  variables {
    hostname = "argocd.example.com"
    ingress = {
      enabled             = true
      backend_config_name = "my-custom-config"
    }
  }

  # backend_config_name renames the BackendConfig only. The Service keeps the chart's name, so the
  # output must track release_name, or the documented port-forward target does not exist.
  assert {
    condition     = output.server_service_name == "argocd-server"
    error_message = "server_service_name must be the Service name, not backend_config_name."
  }

  # The annotation is the one place the override is meant to apply.
  assert {
    condition     = yamldecode(output.values_yaml_effective).server.service.annotations["cloud.google.com/backend-config"] == "{\"default\":\"my-custom-config\"}"
    error_message = "The backend-config annotation must use the caller's override."
  }
}

run "managed_certificate_name_tracks_the_hostname" {
  command = plan

  variables {
    hostname = "argocd.example.com"
    ingress  = { enabled = true }
    frontend = {
      certificate_mode = "managed"
    }
  }

  # A managed certificate is immutable, so a hostname change replaces it. The name must move with
  # the hostname or create_before_destroy collides with the certificate it is replacing.
  assert {
    condition     = google_compute_managed_ssl_certificate.argocd[0].name != "argocd-test-cert"
    error_message = "The generated certificate name must not be independent of the hostname."
  }

  assert {
    condition     = startswith(google_compute_managed_ssl_certificate.argocd[0].name, "argocd-test-cert-")
    error_message = "The generated certificate name must keep its stable prefix and add a hostname-derived suffix."
  }

  # The ingress annotation names the certificate the load balancer will look for. If it drifts from
  # the resource name the load balancer serves nothing, so the two must come from the same place.
  assert {
    condition = (
      yamldecode(output.values_yaml_effective).server.ingress.annotations["ingress.gcp.kubernetes.io/pre-shared-cert"]
      == google_compute_managed_ssl_certificate.argocd[0].name
    )
    error_message = "The pre-shared-cert annotation must equal the certificate resource name."
  }

  # RFC1035: lowercase letters, digits and hyphens, 63 characters max.
  assert {
    condition = (
      can(regex("^[a-z]([-a-z0-9]*[a-z0-9])?$", google_compute_managed_ssl_certificate.argocd[0].name)) &&
      length(google_compute_managed_ssl_certificate.argocd[0].name) <= 63
    )
    error_message = "The generated certificate name must satisfy RFC1035."
  }
}

run "ingress_end_to_end_tls_wiring" {
  command = plan

  variables {
    hostname = "argocd.aiplatform.agcocorp.com"
    ingress  = { enabled = true }
  }

  assert {
    condition     = yamldecode(output.values_yaml_effective).server.ingress.gke.managedCertificate.create == false
    error_message = "managedCertificate.create defaults to TRUE and must be disabled when using a pre-shared certificate, or a second cert sits in Provisioning forever."
  }

  assert {
    condition     = yamldecode(output.values_yaml_effective).server.ingress.gke.backendConfig.healthCheck.type == "HTTPS"
    error_message = "The health check must be HTTPS. HTTP hits argocd-server's 307; HTTP2 is never answered on /healthz."
  }

  assert {
    condition     = yamldecode(output.values_yaml_effective).server.service.annotations["cloud.google.com/backend-config"] == "{\"default\":\"argocd-server\"}"
    error_message = "backend-config must be keyed \"default\": keyed by port name it attaches to a port the LB never uses, and the health check and timeout revert to defaults."
  }

  assert {
    condition = (
      yamldecode(output.values_yaml_effective).server.service.annotations["cloud.google.com/neg"] == "{\"ingress\":true}" &&
      yamldecode(output.values_yaml_effective).server.service.annotations["cloud.google.com/app-protocols"] == "{\"https\":\"HTTPS\"}"
    )
    error_message = "The chart emits neither the NEG nor the app-protocols annotation; both are the module's job."
  }

  assert {
    condition     = yamldecode(output.values_yaml_effective).server.ingress.gke.backendConfig.timeoutSec == 3600
    error_message = "The backend timeout must be raised from the 30s GCP default for Argo CD's streaming endpoints."
  }

  assert {
    condition = (
      google_compute_global_address.argocd[0].name == "argocd-test-ip" &&
      google_compute_global_address.argocd[0].deletion_policy == "PREVENT"
    )
    error_message = "The global address must follow the naming convention and be protected: recreating it changes the IP and invalidates DNS."
  }

  assert {
    condition     = google_compute_managed_ssl_certificate.argocd[0].managed[0].domains == tolist([var.hostname])
    error_message = "The certificate must cover exactly the hostname served."
  }

  assert {
    condition = (
      yamldecode(output.values_yaml_effective).server.ingress.annotations["kubernetes.io/ingress.global-static-ip-name"] == "argocd-test-ip" &&
      startswith(yamldecode(output.values_yaml_effective).server.ingress.annotations["ingress.gcp.kubernetes.io/pre-shared-cert"], "argocd-test-cert-") &&
      yamldecode(output.values_yaml_effective).global.domain == "argocd.aiplatform.agcocorp.com"
    )
    error_message = "The Ingress must bind the address by NAME, reference the pre-shared cert, and set global.domain."
  }
}

run "address_deletion_policy_defaults_to_prevent_and_is_overridable" {
  command = plan

  variables {
    hostname = "argocd.example.com"
    ingress  = { enabled = true }
    frontend = {
      create_global_address = true
    }
  }

  # Losing this address changes the IP behind a live DNS record, so the default protects it.
  assert {
    condition     = google_compute_global_address.argocd[0].deletion_policy == "PREVENT"
    error_message = "The global address must default to PREVENT."
  }
}

run "address_deletion_policy_can_be_relaxed_for_removal" {
  command = plan

  variables {
    hostname = "argocd.example.com"
    ingress  = { enabled = true }
    frontend = {
      create_global_address   = true
      address_deletion_policy = "DELETE"
    }
  }

  # PREVENT blocks the documented enabled = false path, so a caller must be able to relax it
  # first. The provider reads the policy from state, so this has to be a separate apply.
  assert {
    condition     = google_compute_global_address.argocd[0].deletion_policy == "DELETE"
    error_message = "address_deletion_policy must be overridable, or an address this module created cannot be removed."
  }
}

run "ephemeral_ip_emits_no_static_ip_annotation" {
  command = plan

  variables {
    hostname = "argocd.aiplatform.agcocorp.com"
    ingress  = { enabled = true }
    frontend = {
      create_global_address = false
      certificate_mode      = "none"
    }
  }

  assert {
    condition     = !contains(keys(yamldecode(output.values_yaml_effective).server.ingress.annotations), "kubernetes.io/ingress.global-static-ip-name")
    error_message = "With no address to bind, the static-IP annotation must be omitted entirely — binding a name that does not exist leaves the Ingress with no IP."
  }

  assert {
    condition     = !contains(keys(yamldecode(output.values_yaml_effective).server.ingress.annotations), "ingress.gcp.kubernetes.io/pre-shared-cert")
    error_message = "With no certificate to bind, the pre-shared-cert annotation must be omitted."
  }

  assert {
    condition = (
      yamldecode(output.values_yaml_effective).server.ingress.enabled == true &&
      yamldecode(output.values_yaml_effective).server.ingress.controller == "gke" &&
      yamldecode(output.values_yaml_effective).server.ingress.ingressClassName == "gce"
    )
    error_message = "Ephemeral mode must still produce a GCE ingress."
  }

  assert {
    condition     = yamldecode(output.values_yaml_effective).server.ingress.gke.frontendConfig.redirectToHttps.enabled == false
    error_message = "With no certificate bound, the HTTP->HTTPS redirect must default off."
  }

  assert {
    condition = (
      length(google_compute_global_address.argocd) == 0 &&
      length(google_compute_managed_ssl_certificate.argocd) == 0 &&
      length(data.google_compute_global_address.argocd) == 0
    )
    error_message = "Ephemeral mode must reserve nothing and look nothing up."
  }

  assert {
    condition     = output.ip_is_ephemeral == true && output.global_address == null
    error_message = "Ephemeral mode must report itself, and hold no reserved address."
  }

  assert {
    condition     = output.url == "http://argocd.aiplatform.agcocorp.com"
    error_message = "With no certificate the front end serves plain HTTP, and the URL must say so."
  }
}

run "externally_owned_address_is_bound_not_created" {
  command = plan

  variables {
    hostname = "argocd.aiplatform.agcocorp.com"
    ingress  = { enabled = true }
    frontend = {
      create_global_address = false
      global_address_name   = "argocd-prd-ip-from-ticket"
      certificate_mode      = "managed"
    }
  }

  assert {
    condition     = yamldecode(output.values_yaml_effective).server.ingress.annotations["kubernetes.io/ingress.global-static-ip-name"] == "argocd-prd-ip-from-ticket"
    error_message = "An externally owned address must still be bound by name."
  }

  assert {
    condition     = length(google_compute_global_address.argocd) == 0
    error_message = "An externally owned address must not be created here."
  }

  assert {
    condition     = length(data.google_compute_global_address.argocd) == 1
    error_message = "An externally owned address must be looked up so a wrong name fails at plan time."
  }

  assert {
    condition     = output.ip_is_ephemeral == false
    error_message = "Binding a named address is not ephemeral."
  }

  assert {
    condition     = yamldecode(output.values_yaml_effective).server.ingress.gke.frontendConfig.redirectToHttps.enabled == true
    error_message = "With a certificate bound, the HTTP->HTTPS redirect must default on."
  }

  assert {
    condition     = output.url == "https://argocd.aiplatform.agcocorp.com"
    error_message = "With a certificate the URL must be https."
  }
}

run "secret_mode_without_its_object_is_rejected" {
  command = plan

  variables {
    hostname = "argocd.example.com"
    ingress  = { enabled = true }
    frontend = { certificate_mode = "secret" }
  }

  # Without this the three data sources dereference a null and emit "Attempt to get attribute from
  # null value" against data.tf, which does not tell the caller what they got wrong.
  expect_failures = [var.certificate_secret_manager]
}

run "secret_certificate_mode" {
  command = plan

  variables {
    hostname = "argocd.aiplatform.agcocorp.com"
    ingress  = { enabled = true }
    frontend = {
      create_global_address = false
      certificate_mode      = "secret"
    }
    certificate_secret_manager = {
      certificate_secret = "agco-dt-aiplatform-crt-pubkey"
      ca_secret          = "agco-dt-aiplatform-DigiCertCA"
      private_key_secret = "agco-dt-aiplatform-pvtkey"
      project            = "prj-t-ai-voxel51-ep7n"
    }
  }

  assert {
    condition     = length(kubernetes_secret_v1.server_ingress_tls) == 1 && kubernetes_secret_v1.server_ingress_tls[0].type == "kubernetes.io/tls"
    error_message = "secret mode must create a kubernetes.io/tls Secret."
  }

  assert {
    condition     = yamldecode(output.values_yaml_effective).server.ingress.tls == false
    error_message = "server.ingress.tls must stay false — it would bind the backend's own argocd-server-tls Secret."
  }

  assert {
    condition = (
      yamldecode(output.values_yaml_effective).server.ingress.extraTls[0].secretName == "argocd-server-ingress-tls" &&
      yamldecode(output.values_yaml_effective).server.ingress.extraTls[0].hosts[0] == "argocd.aiplatform.agcocorp.com"
    )
    error_message = "The certificate must be bound through extraTls with its own Secret name and the served hostname."
  }

  assert {
    condition = (
      length(google_compute_managed_ssl_certificate.argocd) == 0 &&
      !contains(keys(yamldecode(output.values_yaml_effective).server.ingress.annotations), "ingress.gcp.kubernetes.io/pre-shared-cert")
    )
    error_message = "secret mode must create no managed certificate and emit no pre-shared-cert annotation."
  }

  assert {
    condition = (
      yamldecode(output.values_yaml_effective).server.ingress.gke.frontendConfig.redirectToHttps.enabled == true &&
      output.url == "https://argocd.aiplatform.agcocorp.com" &&
      output.certificate_mode == "secret"
    )
    error_message = "With a certificate bound the front end must redirect to HTTPS and report an https URL."
  }
}

run "managed_clusters_and_identity" {
  command = plan

  variables {
    gcp_service_account = "sa-argocd@prj-p-ai-platform-w5vv.iam.gserviceaccount.com"
    managed_clusters = {
      tst = {
        server = "https://10.0.0.1"
        config = {
          execProviderConfig = {
            command    = "argocd-k8s-auth"
            args       = ["gcp"]
            apiVersion = "client.authentication.k8s.io/v1beta1"
          }
          tlsClientConfig = { insecure = false, caData = "dGVzdA==" }
        }
      }
    }
  }

  assert {
    condition     = yamldecode(output.values_yaml_effective).configs.clusterCredentials.tst.server == "https://10.0.0.1"
    error_message = "Managed clusters must flow to configs.clusterCredentials, which is what applies the secret-type label."
  }

  assert {
    condition     = yamldecode(output.values_yaml_effective).configs.clusterCredentials.tst.config.execProviderConfig.command == "argocd-k8s-auth"
    error_message = "GKE cluster registration must use the exec provider, not a static bearer token."
  }

  assert {
    condition = alltrue([
      for c in ["controller", "server", "repoServer"] :
      yamldecode(output.values_yaml_effective)[c].serviceAccount.annotations["iam.gke.io/gcp-service-account"] == var.gcp_service_account
    ])
    error_message = "Workload Identity must be annotated on controller, server AND repo-server; annotate only the controller and the UI half-works."
  }
}

run "disabled_creates_nothing_and_reads_nothing" {
  command = plan

  variables {
    enabled  = false
    hostname = "argocd.aiplatform.agcocorp.com"
    ingress  = { enabled = true }
    frontend = {
      create_global_address = false
      global_address_name   = "ai-platform-test-argocd"
      certificate_mode      = "secret"
    }
    certificate_secret_manager = {
      certificate_secret = "agco-dt-aiplatform-crt-pubkey"
      ca_secret          = "agco-dt-aiplatform-DigiCertCA"
      private_key_secret = "agco-dt-aiplatform-pvtkey"
    }
  }

  assert {
    condition = (
      length(kubernetes_namespace_v1.argocd) == 0 &&
      length(kubernetes_secret_v1.server_ingress_tls) == 0 &&
      length(google_compute_global_address.argocd) == 0 &&
      length(google_compute_managed_ssl_certificate.argocd) == 0
    )
    error_message = "Disabled must own no resources."
  }

  assert {
    condition = (
      length(data.google_secret_manager_secret_version.tls_certificate) == 0 &&
      length(data.google_secret_manager_secret_version.tls_ca) == 0 &&
      length(data.google_secret_manager_secret_version.tls_private_key) == 0 &&
      length(data.google_compute_global_address.argocd) == 0 &&
      length(data.kubernetes_ingress_v1.argocd) == 0
    )
    error_message = "Disabled must read no data sources, or removal would still need the credentials the install needed."
  }
}

run "enabled_defaults_true" {
  command = plan

  assert {
    condition     = length(kubernetes_namespace_v1.argocd) == 1
    error_message = "enabled must default to true so existing callers are unaffected."
  }
}

run "chart_is_pinned" {
  command = plan

  assert {
    condition = (
      output.chart.version == "10.4.0" &&
      output.chart.name == "argo-cd" &&
      output.chart.repository == "https://argoproj.github.io/argo-helm"
    )
    error_message = "The chart must be pinned to a specific version from the upstream argo-helm repository."
  }

  assert {
    condition     = kubernetes_namespace_v1.argocd[0].metadata[0].labels["pod-security.kubernetes.io/enforce"] == "restricted"
    error_message = "The namespace must assert Pod Security Admission restricted."
  }
}

run "default_deny_ingress_ships_the_subchart_policies_it_needs" {
  command = plan

  variables {
    high_availability = true
    metrics_enabled   = true
  }

  assert {
    condition = length([
      for o in local.subchart_network_policies : o
      if try(o.metadata.name, "") == "${var.release_name}-redis-ha-server-ingress"
    ]) == 1
    error_message = "defaultDenyIngress is on but no redis ingress policy is rendered — redis replication will stall at repl=connecting."
  }

  assert {
    condition = anytrue([
      for o in local.subchart_network_policies :
      anytrue([
        for f in try(o.spec.ingress[0].from, []) :
        try(f.podSelector.matchLabels.app, "") == "redis-ha-haproxy"
      ])
      if try(o.metadata.name, "") == "${var.release_name}-redis-ha-server-ingress"
    ])
    error_message = "The redis ingress policy must admit haproxy as well as redis, or argocd cannot read the cache."
  }

  assert {
    condition = length([
      for o in local.subchart_network_policies : o
      if try(o.metadata.name, "") == "${var.release_name}-redis-ha-haproxy-ingress"
    ]) == 1
    error_message = "defaultDenyIngress is on but no haproxy ingress policy is rendered — every component will log dial tcp <haproxy>:6379: i/o timeout."
  }

  assert {
    condition = length([
      for o in local.subchart_network_policies : o
      if try(o.metadata.name, "") == "${var.release_name}-allow-managed-prometheus"
    ]) == 1
    error_message = "metrics are enabled under a default-deny but no gmp-system ingress policy is rendered — scrapes will be silently dropped."
  }
}

run "no_default_deny_means_no_compensating_policies" {
  command = plan

  variables {
    high_availability = true
    network_policy    = { default_deny_ingress = false }
  }

  assert {
    condition     = length(local.subchart_network_policies) == 0
    error_message = "With the default-deny off, nothing isolates redis or haproxy, so the compensating policies are dead weight."
  }
}

run "sso_renders_oidc_config_without_leaking_the_secret" {
  command = plan

  variables {
    sso = {
      issuer               = "https://login.microsoftonline.com/05bb6aae-66a3-4a26-9424-da187cccfae4/v2.0"
      client_id            = "0ea28a10-80da-4877-8086-765eb5a4e752"
      client_secret_secret = "agco-dt-aiplatform-tst-argocd-sso-secret"
    }
  }

  assert {
    condition     = strcontains(local.sso_cm["oidc.config"], "\"clientSecret\": \"$oidc.azure.clientSecret\"")
    error_message = "oidc.config must reference the secret, not embed it — configs.cm becomes a world-readable ConfigMap."
  }

  assert {
    condition     = !strcontains(local.sso_cm["oidc.config"], "\"groups\"")
    error_message = "requestedScopes must NOT include groups — Entra rejects it (AADSTS650053) and login fails at the callback."
  }

  assert {
    condition     = strcontains(local.sso_cm["oidc.config"], "/v2.0")
    error_message = "The issuer must be the v2.0 endpoint."
  }

  assert {
    condition     = !strcontains(local.sso_cm["oidc.config"], "agco-dt-aiplatform-tst-argocd-sso-secret")
    error_message = "oidc.config must not name or embed the Secret Manager material."
  }

  assert {
    condition     = local.chart_values.dex.enabled == false
    error_message = "dex must remain disabled when direct OIDC is configured."
  }
}

run "no_sso_renders_no_oidc_config" {
  command = plan

  assert {
    condition     = length(keys(local.sso_cm)) == 0
    error_message = "With sso null the module must emit no oidc.config at all."
  }
}

run "additional_secrets_land_in_the_target_namespace" {
  command = plan

  variables {
    additional_secrets = {
      grafana_sso = {
        namespace   = "monitoring"
        secret_name = "grafana-sso"
        data = {
          GF_AUTH_AZUREAD_CLIENT_SECRET = "agco-dt-aiplatform-tst-grafana-sso-secret"
        }
      }
    }
  }

  assert {
    condition = (
      length(kubernetes_secret_v1.additional) == 1 &&
      kubernetes_secret_v1.additional["grafana_sso"].metadata[0].name == "grafana-sso" &&
      kubernetes_secret_v1.additional["grafana_sso"].metadata[0].namespace == "monitoring"
    )
    error_message = "additional_secrets must render one Opaque Secret per entry, in the namespace the caller named."
  }

  assert {
    condition     = length(data.google_secret_manager_secret_version.additional) == 1
    error_message = "One Secret Manager read per key, flattened as <entry>/<key>."
  }

  # The namespace is deliberately not created: Argo CD owns `monitoring`, and an owner that can
  # create it can also delete it on an enabled = false teardown.
  assert {
    condition     = length(kubernetes_namespace_v1.additional_tls) == 0
    error_message = "additional_secrets must not create a namespace; only additional_tls_secrets does, and only when asked."
  }
}

run "disabled_creates_no_additional_secrets" {
  command = plan

  variables {
    enabled = false
    additional_secrets = {
      grafana_sso = {
        namespace   = "monitoring"
        secret_name = "grafana-sso"
        data = {
          GF_AUTH_AZUREAD_CLIENT_SECRET = "agco-dt-aiplatform-tst-grafana-sso-secret"
        }
      }
    }
  }

  assert {
    condition = (
      length(kubernetes_secret_v1.additional) == 0 &&
      length(data.google_secret_manager_secret_version.additional) == 0
    )
    error_message = "A torn-down environment must neither own the Secret nor read the credential."
  }
}
