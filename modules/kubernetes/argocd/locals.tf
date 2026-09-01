locals {

  sso_enabled = var.enabled && var.sso != null

  # OIDC block for argocd-cm. clientSecret is a reference resolved against argocd-secret at
  # runtime, so the credential never lands in the ConfigMap.
  sso_cm = !local.sso_enabled ? {} : {
    "oidc.config" = yamlencode(merge(
      {
        name         = var.sso.display_name
        issuer       = var.sso.issuer
        clientID     = var.sso.client_id
        clientSecret = "$oidc.azure.clientSecret"

        requestedScopes = var.sso.requested_scopes
      },
      var.sso.logout_redirect_url == null ? {} : {
        logoutURL = var.sso.logout_redirect_url
      },
    ))
  }

  # Policies the argo-cd chart does not ship. default_deny_ingress isolates every pod in the
  # namespace, and the chart only allows its own four components, leaving the redis-ha
  # subchart's pods with no rule admitting them.
  redis_ha_network_policies = local.ha && var.network_policy.create && var.network_policy.default_deny_ingress ? [
    {
      apiVersion = "networking.k8s.io/v1"
      kind       = "NetworkPolicy"
      metadata   = { name = "${var.release_name}-redis-ha-server-ingress" }
      spec = {
        podSelector = { matchLabels = { app = "redis-ha", release = var.release_name } }
        policyTypes = ["Ingress"]
        ingress = [{
          from = [
            { podSelector = { matchLabels = { app = "redis-ha", release = var.release_name } } },
            { podSelector = { matchLabels = { app = "redis-ha-haproxy", release = var.release_name } } },
          ]
          ports = [
            { protocol = "TCP", port = 6379 },
            { protocol = "TCP", port = 26379 },
          ]
        }]
      }
    },
    {
      apiVersion = "networking.k8s.io/v1"
      kind       = "NetworkPolicy"
      metadata   = { name = "${var.release_name}-redis-ha-haproxy-ingress" }
      spec = {
        podSelector = { matchLabels = { app = "redis-ha-haproxy", release = var.release_name } }
        policyTypes = ["Ingress"]
        ingress = [{
          from  = [{ podSelector = {} }]
          ports = [{ protocol = "TCP", port = 6379 }]
        }]
      }
    },
  ] : []

  # Admits the Managed Prometheus collectors to the metrics ports. Without this a default deny
  # drops every scrape, which surfaces as missing metrics rather than an error.
  metrics_network_policies = var.metrics_enabled && var.network_policy.create && var.network_policy.default_deny_ingress ? [
    {
      apiVersion = "networking.k8s.io/v1"
      kind       = "NetworkPolicy"
      metadata   = { name = "${var.release_name}-allow-managed-prometheus" }
      spec = {
        podSelector = {}
        policyTypes = ["Ingress"]
        ingress = [{
          from = [{
            namespaceSelector = { matchLabels = { "kubernetes.io/metadata.name" = "gmp-system" } }
          }]
          ports = [
            { protocol = "TCP", port = 8080 },
            { protocol = "TCP", port = 8082 },
            { protocol = "TCP", port = 8083 },
            { protocol = "TCP", port = 8084 },
            { protocol = "TCP", port = 9101 },
          ]
        }]
      }
    },
  ] : []

  subchart_network_policies = concat(local.redis_ha_network_policies, local.metrics_network_policies)

  ha = var.high_availability

  global_address_name = (
    var.frontend.create_global_address
    ? coalesce(var.frontend.global_address_name, "${var.release_name}-${var.environment}-ip")
    : var.frontend.global_address_name
  )

  # A managed certificate is immutable: changing managed.domains replaces it. The generated name
  # therefore carries a suffix derived from the hostname, so the replacement gets a new name and
  # create_before_destroy can build it before the old one is removed. A name that did not move
  # would collide, because certificate names are unique within a project.
  #
  # RFC1035 applies: lowercase letters, digits and hyphens only, 63 characters max. The hostname
  # cannot be embedded directly, hence the hash.
  #
  # An explicit certificate_name is used as given. The caller owns that name and is responsible
  # for changing it when the hostname changes.
  # hostname is nullable and this local is evaluated whatever the mode, so it must tolerate null.
  # A managed certificate without a hostname is invalid anyway: the resource sets
  # managed.domains = [var.hostname] and the API rejects an empty domain list.
  certificate_name_suffix = var.hostname == null ? "" : substr(sha256(var.hostname), 0, 8)

  certificate_name = (
    var.frontend.certificate_mode == "managed"
    ? coalesce(
      var.frontend.certificate_name,
      "${var.release_name}-${var.environment}-cert-${local.certificate_name_suffix}",
    )
    : var.frontend.certificate_mode == "pre_shared" ? var.frontend.certificate_name : null
  )

  uses_secret_certificate = var.enabled && var.ingress.enabled && var.frontend.certificate_mode == "secret"

  tls_secret_name = (
    local.uses_secret_certificate
    ? coalesce(var.frontend.tls_secret_name, "${var.release_name}-server-ingress-tls")
    : null
  )

  # Leaf certificate followed by the CA chain, in the order the load balancer expects.
  certificate_chain = join("\n", compact([
    trimspace(try(data.google_secret_manager_secret_version.tls_certificate[0].secret_data, "")),
    trimspace(try(data.google_secret_manager_secret_version.tls_ca[0].secret_data, "")),
  ]))

  has_certificate = local.certificate_name != null || local.tls_secret_name != null

  redirect_to_https = (
    var.ingress.redirect_to_https != null
    ? var.ingress.redirect_to_https
    : local.has_certificate
  )

  # The chart names every object after the release, so this is the Service and the Ingress name.
  # Distinct from backend_config_name below, which the caller may override: that renames the
  # BackendConfig only, never the Service.
  server_fullname = "${var.release_name}-server"

  backend_config_name = coalesce(var.ingress.backend_config_name, local.server_fullname)

  controller_replicas      = local.ha ? var.replicas.controller : 1
  server_min_replicas      = local.ha ? var.replicas.server_min : 1
  application_set_replicas = local.ha ? var.replicas.application_set : 1

  # Requests and limits for every component. Required, not tuning: the HA autoscalers target a
  # percentage of the request, so without them the HPA has no denominator and does not scale.
  resources = {
    controller = {
      requests = { cpu = var.resources.controller.cpu_request, memory = var.resources.controller.memory_request }
      limits   = { cpu = var.resources.controller.cpu_limit, memory = var.resources.controller.memory_limit }
    }
    server = {
      requests = { cpu = var.resources.server.cpu_request, memory = var.resources.server.memory_request }
      limits   = { cpu = var.resources.server.cpu_limit, memory = var.resources.server.memory_limit }
    }
    repo_server = {
      requests = {
        cpu               = var.resources.repo_server.cpu_request
        memory            = var.resources.repo_server.memory_request
        ephemeral-storage = var.resources.repo_server.ephemeral_storage_request
      }
      limits = {
        cpu               = var.resources.repo_server.cpu_limit
        memory            = var.resources.repo_server.memory_limit
        ephemeral-storage = var.resources.repo_server.ephemeral_storage_limit
      }
    }
    application_set = {
      requests = { cpu = var.resources.application_set.cpu_request, memory = var.resources.application_set.memory_request }
      limits   = { cpu = var.resources.application_set.cpu_limit, memory = var.resources.application_set.memory_limit }
    }
    redis = {
      requests = { cpu = var.resources.redis.cpu_request, memory = var.resources.redis.memory_request }
      limits   = { cpu = var.resources.redis.cpu_limit, memory = var.resources.redis.memory_limit }
    }
    sentinel = {
      requests = { cpu = var.resources.sentinel.cpu_request, memory = var.resources.sentinel.memory_request }
      limits   = { cpu = var.resources.sentinel.cpu_limit, memory = var.resources.sentinel.memory_limit }
    }
    haproxy = {
      requests = { cpu = var.resources.haproxy.cpu_request, memory = var.resources.haproxy.memory_request }
      limits   = { cpu = var.resources.haproxy.cpu_limit, memory = var.resources.haproxy.memory_limit }
    }
    sidecar = {
      requests = { cpu = var.resources.sidecar.cpu_request, memory = var.resources.sidecar.memory_request }
      limits   = { cpu = var.resources.sidecar.cpu_limit, memory = var.resources.sidecar.memory_limit }
    }
  }

  # Go soft memory limit per component, sized under each memory limit. The chart has no field
  # for this, so it is delivered through each component's env.
  gomemlimit = {
    controller      = var.resources.controller.gomemlimit
    server          = var.resources.server.gomemlimit
    repo_server     = var.resources.repo_server.gomemlimit
    application_set = var.resources.application_set.gomemlimit
  }

  gomemlimit_env = {
    for component, limit in local.gomemlimit :
    component => limit == null ? [] : [{ name = "GOMEMLIMIT", value = limit }]
  }

  repo_server_env = concat(
    local.gomemlimit_env.repo_server,
    [{ name = "ARGOCD_EXEC_TIMEOUT", value = var.scale.exec_timeout }],
  )

  controller_env = concat(
    local.gomemlimit_env.controller,
    [
      { name = "ARGOCD_CONTROLLER_REPLICAS", value = tostring(local.controller_replicas) },
      { name = "ARGOCD_APPLICATION_TREE_SHARD_SIZE", value = tostring(var.scale.application_tree_shard_size) },
    ],
  )

  server_env = concat(
    local.gomemlimit_env.server,
    [{ name = "ARGOCD_API_SERVER_REPLICAS", value = tostring(local.server_min_replicas) }],
  )

  # The chart emits none of these. neg enables container-native load balancing, backend-config
  # attaches the health check and timeout, and app-protocols must agree with health_check.type.
  server_service_annotations = var.ingress.enabled ? {
    "cloud.google.com/neg"            = jsonencode({ ingress = true })
    "cloud.google.com/backend-config" = jsonencode({ default = local.backend_config_name })
    "cloud.google.com/app-protocols"  = jsonencode({ https = var.ingress.health_check.type })
  } : {}

  server_ingress = {
    enabled          = var.ingress.enabled
    controller       = "gke"
    ingressClassName = var.ingress.ingress_class_name

    annotations = merge(
      var.ingress.enabled && local.global_address_name != null ? {
        "kubernetes.io/ingress.global-static-ip-name" = local.global_address_name
      } : {},
      var.ingress.enabled && local.certificate_name != null ? {
        "ingress.gcp.kubernetes.io/pre-shared-cert" = local.certificate_name
      } : {},
      var.ingress.annotations,
    )

    tls = false
    extraTls = local.tls_secret_name == null ? [] : [{
      hosts      = [var.hostname]
      secretName = local.tls_secret_name
    }]

    gke = {
      managedCertificate = {
        create = false
      }

      backendConfig = {
        healthCheck = {
          checkIntervalSec   = var.ingress.health_check.check_interval_sec
          timeoutSec         = var.ingress.health_check.timeout_sec
          healthyThreshold   = var.ingress.health_check.healthy_threshold
          unhealthyThreshold = var.ingress.health_check.unhealthy_threshold
          type               = var.ingress.health_check.type
          requestPath        = var.ingress.health_check.request_path
          port               = var.ingress.health_check.port
        }
        timeoutSec = var.ingress.backend_timeout_sec
      }

      frontendConfig = {
        redirectToHttps = {
          enabled = local.redirect_to_https
        }
      }
    }
  }

  workload_identity_annotations = var.gcp_service_account == null ? {} : {
    "iam.gke.io/gcp-service-account" = var.gcp_service_account
  }

  service_account = {
    create      = true
    annotations = local.workload_identity_annotations
  }

  metrics = {
    enabled        = var.metrics_enabled
    serviceMonitor = { enabled = false }
  }

  chart_values = {
    global = merge(
      {
        nodeSelector = var.node_selector
        tolerations  = var.tolerations

        logging = {
          format = var.log_format
          level  = var.log_level
        }

        networkPolicy = {
          create             = var.network_policy.create
          defaultDenyIngress = var.network_policy.default_deny_ingress
        }
      },
      var.hostname == null ? {} : { domain = var.hostname },
      var.zone_spread ? {
        topologySpreadConstraints = [{
          maxSkew           = 1
          topologyKey       = "topology.kubernetes.io/zone"
          whenUnsatisfiable = "ScheduleAnyway"
        }]
      } : {},
    )

    crds = {
      install = true
      keep    = true
      annotations = {
        "argocd.argoproj.io/sync-options" = "ServerSideApply=true"
      }
    }

    configs = {
      params = merge(
        {
          "controller.status.processors"    = tostring(var.scale.status_processors)
          "controller.operation.processors" = tostring(var.scale.operation_processors)
          "controller.sharding.algorithm"   = var.controller_sharding

          "reposerver.parallelism.limit"     = tostring(var.scale.parallelism_limit)
          "reposerver.repo.cache.expiration" = var.scale.repo_cache_expiration

          "reposerver.max.combined.directory.manifests.size" = var.scale.max_directory_manifests_size

          "server.glob.cache.size" = tostring(var.scale.glob_cache_size)

          "server.tls.minversion"     = "1.2"
          "reposerver.tls.minversion" = "1.2"

          "server.profile.enabled"                   = "false"
          "controller.profile.enabled"               = "false"
          "reposerver.profile.enabled"               = "false"
          "applicationsetcontroller.profile.enabled" = "false"
        },
        local.application_set_replicas > 1 ? {
          "applicationsetcontroller.enable.leader.election" = "true"
        } : {},
        var.extra_params,
      )

      cm = merge(
        {
          "exec.enabled"            = "false"
          "admin.enabled"           = tostring(var.admin_enabled)
          "users.anonymous.enabled" = tostring(var.anonymous_enabled)

          "timeout.reconciliation"        = var.scale.reconciliation_timeout
          "timeout.reconciliation.jitter" = var.scale.reconciliation_jitter
        },
        local.sso_cm,
        var.extra_cm,
      )

      rbac = {
        "policy.default"   = var.rbac.default_policy
        "policy.csv"       = var.rbac.policy_csv
        "policy.matchMode" = var.rbac.match_mode
        scopes             = var.rbac.scopes
      }

      clusterCredentials = var.managed_clusters
      repositories       = var.repositories
    }

    dex = {
      enabled = false
    }
    notifications = {
      enabled = false
    }

    controller = {
      replicas       = local.controller_replicas
      resources      = local.resources.controller
      env            = local.controller_env
      metrics        = local.metrics
      serviceAccount = local.service_account

      pdb = { enabled = local.controller_replicas > 1, maxUnavailable = 1 }

      dynamicClusterDistribution = false
    }

    server = merge(
      {
        resources      = local.resources.server
        env            = local.server_env
        metrics        = local.metrics
        serviceAccount = local.service_account

        autoscaling = {
          enabled     = local.ha
          minReplicas = var.replicas.server_min
          maxReplicas = var.replicas.server_max
        }
        pdb = { enabled = local.ha, maxUnavailable = 1 }

        service = {
          annotations = local.server_service_annotations
        }
        ingress = local.server_ingress
      },
      local.ha ? {} : { replicas = 1 },
    )

    repoServer = merge(
      {
        resources      = local.resources.repo_server
        env            = local.repo_server_env
        metrics        = local.metrics
        serviceAccount = local.service_account

        autoscaling = {
          enabled     = local.ha
          minReplicas = var.replicas.repo_server_min
          maxReplicas = var.replicas.repo_server_max
        }
        pdb = { enabled = local.ha, maxUnavailable = 1 }
      },
      var.repo_server_emptydir_size_limit == null ? {} : {
        emptyDir = { sizeLimit = var.repo_server_emptydir_size_limit }
      },
      local.ha ? {} : { replicas = 1 },
    )

    applicationSet = {
      replicas  = local.application_set_replicas
      resources = local.resources.application_set
      metrics   = local.metrics
      pdb       = { enabled = local.application_set_replicas > 1, maxUnavailable = 1 }

      extraEnv = local.gomemlimit_env.application_set
    }

    "redis-ha" = {
      enabled = local.ha

      # The subchart does not read global.nodeSelector or global.tolerations: its templates use
      # .Values.tolerations, which resolves inside the subchart and defaults to []. Without these
      # the redis and haproxy pods carry no toleration, stay Pending on a tainted pool, and the
      # autoscaler refuses to help because a new node would not fit them either. The parent
      # chart's own components are unaffected, so the install half-succeeds and times out.
      nodeSelector = var.node_selector
      tolerations  = var.tolerations

      podDisruptionBudget = { maxUnavailable = 1 }

      redis    = { resources = local.resources.redis }
      sentinel = { resources = local.resources.sentinel }

      haproxy = {
        enabled      = true
        nodeSelector = var.node_selector
        tolerations  = var.tolerations

        podDisruptionBudget = { maxUnavailable = 1 }
        resources           = local.resources.haproxy
        init                = { resources = local.resources.sidecar }
      }

      init                = { resources = local.resources.sidecar }
      splitBrainDetection = { resources = local.resources.sidecar }

      topologySpreadConstraints = {
        enabled           = var.zone_spread
        maxSkew           = 1
        topologyKey       = "topology.kubernetes.io/zone"
        whenUnsatisfiable = "ScheduleAnyway"
      }
    }

    redis = {
      enabled   = !local.ha
      resources = local.resources.redis
    }

    redisSecretInit = {
      resources = local.resources.sidecar
    }

    extraObjects = concat(local.subchart_network_policies, var.extra_objects)
  }

  # Assembled once. merge is shallow, so building configs.secret in more than one place would
  # silently drop whichever contributor came first.
  sensitive_configs_secret = merge(
    var.admin_password_bcrypt == null ? {} : merge(
      { argocdServerAdminPassword = var.admin_password_bcrypt },
      var.admin_password_mtime == null ? {} : {
        argocdServerAdminPasswordMtime = var.admin_password_mtime
      },
    ),
    !local.sso_enabled ? {} : {
      extra = {
        "oidc.azure.clientSecret" = data.google_secret_manager_secret_version.sso_client_secret[0].secret_data
      }
    },
  )

  # The chart renders each credentialTemplates key as a Secret named argocd-repo-creds-<key>, so
  # the key must be a valid RFC 1123 name: lower case, alphanumeric plus - and ., beginning and
  # ending alphanumeric. A URL is not -- https://github.com/AGCO-AI-Platform-Engineering carries
  # upper case and a slash -- and the API rejects the Secret at apply, long after plan looked fine.
  credential_secret_key = var.repository_credentials_secret == null ? null : trim(
    replace(
      lower(replace(replace(var.repository_credentials_secret.url, "https://", ""), "http://", "")),
      "/[^a-z0-9.-]+/",
      "-",
    ),
    "-.",
  )

  # Assembled from both sources. repository_credentials_secret reads the private key from Secret
  # Manager; repository_credentials takes literal values. A caller may use either or both. The
  # secret-backed entry is keyed by credential_secret_key to keep the two apart; note merge() takes
  # the later argument, so a repository_credentials entry under that same derived name is replaced
  # rather than merged.
  #
  # The enabled guard has to repeat the one on the data source in data.tf. module.release is not
  # gated by count -- it takes create = var.enabled as an input -- so values_yaml is evaluated even
  # when the module is switched off, and an ungated read here fails on an empty index during the
  # documented enabled = false teardown.
  credential_templates = merge(
    var.repository_credentials,
    !var.enabled || var.repository_credentials_secret == null ? {} : {
      (local.credential_secret_key) = {
        url                     = var.repository_credentials_secret.url
        githubAppID             = var.repository_credentials_secret.github_app_id
        githubAppInstallationID = var.repository_credentials_secret.github_app_installation_id
        githubAppPrivateKey     = data.google_secret_manager_secret_version.github_app_private_key[0].secret_data
      }
    },
  )

  sensitive_configs = merge(
    length(keys(local.sensitive_configs_secret)) == 0 ? {} : {
      secret = local.sensitive_configs_secret
    },
    length(keys(local.credential_templates)) == 0 ? {} : {
      credentialTemplates = local.credential_templates
    },
  )

  sensitive_values = length(keys(local.sensitive_configs)) == 0 ? {} : {
    configs = local.sensitive_configs
  }

  # sensitive() is explicit rather than inherited. The admin hash and repository_credentials are
  # sensitive variables and the OIDC secret_data is sensitive by the provider, so this document
  # already carries the marking; wrapping it means a future contributor cannot introduce a
  # non-sensitive contributor and quietly unmark the whole thing.
  #
  # This controls plan and CLI output only. The value is still written to the state file, both by
  # the data source read and by the helm release values, so the state bucket holds it in clear.
  sensitive_values_yaml = sensitive(
    length(keys(local.sensitive_values)) == 0 ? "" : yamlencode(local.sensitive_values)
  )

  # additional_secrets is a map of Secrets, each holding a map of keys, and a data source needs
  # one instance per Secret Manager entry -- so the two levels are flattened to "<entry>/<key>".
  # flatten() over a list of objects rather than merge(...) because merge() with no arguments is
  # not a legal call, and an empty additional_secrets is the normal case.
  additional_secret_versions = {
    for pair in flatten([
      for entry, cfg in var.additional_secrets : [
        for key, secret_manager_name in cfg.data : {
          id      = "${entry}/${key}"
          name    = secret_manager_name
          project = coalesce(cfg.secret_project, var.project)
          version = cfg.secret_version
        }
      ]
    ]) : pair.id => pair
  }
}
