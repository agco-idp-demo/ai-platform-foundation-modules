variable "project" {
  description = "GCP project ID that owns the ingress frontend (global address, certificate)."
  type        = string
}

variable "environment" {
  description = "Environment this instance serves. Names the frontend resources and labels the release."
  type        = string
}

variable "enabled" {
  description = <<-EOT
    Deploy Argo CD. Setting this false destroys the release, the namespace and the TLS Secret,
    and stops every data source being read — so a disabled instance needs no Secret Manager
    access and no reserved address to plan.

    This is the supported way to remove Argo CD without removing the unit. `tg-run.sh` accepts
    only `plan` and `apply`, and no workflow runs `terragrunt destroy`, so deleting the unit
    files would orphan the live resources in state rather than remove them.

    ⚠ What survives, deliberately: the three CRDs carry `helm.sh/resource-policy: keep`. They are
    schema only — every Application, ApplicationSet and AppProject is namespaced and dies with
    the namespace. Re-enabling with the same release_name and namespace re-adopts them, because
    Helm's ownership annotations still match; changing either name makes the reinstall fail with
    "invalid ownership metadata".

    ⚠ Before disabling a live instance, delete any Application CRs first. They carry
    `resources-finalizer.argocd.argoproj.io`, so deleting the namespace with Applications present
    cascade-deletes everything they manage and blocks the namespace on the finalizer.
  EOT
  type        = bool
  default     = true
}

variable "release_name" {
  description = <<-EOT
    Helm release name. Also the prefix of every rendered object name, so it decides the Service
    name the BackendConfig annotation must point at — see var.ingress.backend_config_name.
  EOT
  type        = string
  default     = "argocd"
}

variable "namespace" {
  description = "Namespace to install into."
  type        = string
  default     = "argocd"
}

variable "create_namespace" {
  description = <<-EOT
    Create the namespace with Pod Security Admission labels. The helm-release module hardcodes
    `create_namespace = false`, so unless something else creates it, this must stay true.
  EOT
  type        = bool
  default     = true
}

variable "namespace_labels" {
  description = <<-EOT
    Labels on the created namespace. The defaults assert Pod Security Admission `restricted`
    rather than discovering the policy when the first pod is rejected. Every Argo CD component
    runs non-root and satisfies it.
  EOT
  type        = map(string)
  default = {
    "pod-security.kubernetes.io/enforce"         = "restricted"
    "pod-security.kubernetes.io/enforce-version" = "latest"
  }
}

variable "chart_repository" {
  description = "Helm repository serving the argo-cd chart. Fetched by whoever runs terraform, not by the cluster."
  type        = string
  default     = "https://argoproj.github.io/argo-helm"
}

variable "chart_version" {
  description = "argo-cd chart version. 10.4.0 ships app v3.5.1 and redis-ha 4.38.0."
  type        = string
  default     = "10.4.0"
}

variable "timeout_seconds" {
  description = <<-EOT
    Seconds to wait for the release. The helm-release default of 600 is optimistic: a
    `pre-install` hook Job pulls quay.io/argoproj/argocd and must run to completion before
    anything else renders, then ~14 pods pull onto a cold pool.
  EOT
  type        = number
  default     = 900
}

variable "atomic" {
  description = <<-EOT
    Roll back on failure. False on a first install on purpose: the useful evidence is the failed
    pre-install hook Job's pod events, and atomic deletes them. Turn on once the install is
    known good and the release is only ever upgraded.
  EOT
  type        = bool
  default     = false
}

variable "cleanup_on_fail" {
  description = "Delete newly created resources on a failed release. Same reasoning as atomic."
  type        = bool
  default     = false
}

variable "high_availability" {
  description = <<-EOT
    HA mode: redis-ha (3 servers + 3 haproxy), autoscaled server and repo-server, multiple
    applicationset replicas, PodDisruptionBudgets.

    Upstream, verbatim: "You need at least 3 worker nodes as the HA mode of redis enforces Pods
    to run on separate nodes." In practice the floor is FOUR: redis-ha's server and haproxy sets
    BOTH carry required (hard) anti-affinity on kubernetes.io/hostname, so at three nodes every
    node already hosts one of each and an evicted replica has nowhere to go. It sits Pending.

    Raise the node pool's total_min_node_count to 4 BEFORE enabling the PDBs this turns on, or a
    PDB converts a slow drain into a stuck one.
  EOT
  type        = bool
  default     = true
}

variable "replicas" {
  description = <<-EOT
    Replica counts. The env vars that must track them are set automatically:
      controller.replicas      -> ARGOCD_CONTROLLER_REPLICAS
      server min replicas      -> ARGOCD_API_SERVER_REPLICAS

    Those are not cosmetic. `ARGOCD_MAX_CONCURRENT_LOGIN_REQUESTS_COUNT` is divided equally
    across the declared server replicas, and the controller uses its count for shard assignment.
    A mismatch silently mis-sizes both.

    controller > 1 additionally requires a sharding algorithm — see var.controller_sharding.
  EOT
  type = object({
    controller      = optional(number, 1)
    server_min      = optional(number, 2)
    server_max      = optional(number, 5)
    repo_server_min = optional(number, 2)
    repo_server_max = optional(number, 6)
    application_set = optional(number, 2)
  })
  default = {}
}

variable "controller_sharding" {
  description = <<-EOT
    Sharding algorithm when replicas.controller > 1. Upstream marks `round-robin` and
    `consistent-hashing` EXPERIMENTAL; `legacy` distributes by UID and is non-uniform.

    One replica manages many clusters perfectly well — only shard when the controller is
    genuinely the bottleneck, and set replicas.controller to the number of clusters or fewer.
  EOT
  type        = string
  default     = "legacy"

  validation {
    condition     = contains(["legacy", "round-robin", "consistent-hashing"], var.controller_sharding)
    error_message = "controller_sharding must be legacy, round-robin or consistent-hashing."
  }
}

variable "node_selector" {
  description = <<-EOT
    global.nodeSelector. REPLACES the chart default rather than merging with it, so
    kubernetes.io/os must be carried forward explicitly.
  EOT
  type        = map(string)
  default = {
    "kubernetes.io/os" = "linux"
  }
}

variable "tolerations" {
  description = "global.tolerations. Must match the taint on the pool Argo CD is meant to land on."
  type = list(object({
    key      = optional(string)
    operator = optional(string, "Equal")
    value    = optional(string)
    effect   = optional(string)
  }))
  default = []
}

variable "zone_spread" {
  description = <<-EOT
    Add a soft (ScheduleAnyway) topology spread on topology.kubernetes.io/zone.

    Nothing in the chart spreads by zone: global.topologySpreadConstraints is [], redis-ha's is
    disabled, and every anti-affinity rule — hard and soft — keys on kubernetes.io/hostname.
    Distinct nodes is not distinct zones.

    Keep it soft. A hard spread combined with redis-ha's hard hostname anti-affinity can
    deadlock scheduling outright.
  EOT
  type        = bool
  default     = true
}

variable "scale" {
  description = <<-EOT
    Tuning knobs, all from the upstream High Availability guide. Defaults here are the upstream
    defaults except where noted, so raising them is a deliberate act.

    - status_processors / operation_processors: reconciliation and sync queue concurrency.
      Upstream defaults 20/10; upstream's published sizing for ~1000 applications is 50/25.
    - parallelism_limit: concurrent manifest generations in repo-server. Upstream's stated
      reason for setting it is to avoid OOM kills. 0 means unlimited.
    - repo_cache_expiration: upstream default 24h. Lower it where manifests change without the
      repo changing (a Helm chart pulling a moving dependency).
    - exec_timeout: ARGOCD_EXEC_TIMEOUT, the ceiling on helm/kustomize execution. Default 90s.
      Delivered as a repo-server env var: there is no `exec.timeout` key in argocd-cm.
    - max_directory_manifests_size: a SECURITY control, not just tuning — upstream lists an
      oversized YAML file in a directory app as a denial-of-service vector.
    - application_tree_shard_size: splits the app resource tree across Redis keys. Upstream
      default 0, and upstream explicitly RECOMMENDS 100. Set to 100 here.
    - reconciliation_timeout / jitter: how often Argo CD looks for a new revision without a
      webhook. Jitter spreads the resulting repo-server load.
    - glob_cache_size: compiled RBAC glob patterns cached in the API server.
  EOT
  type = object({
    status_processors            = optional(number, 20)
    operation_processors         = optional(number, 10)
    parallelism_limit            = optional(number, 10)
    repo_cache_expiration        = optional(string, "24h0m0s")
    exec_timeout                 = optional(string, "90s")
    max_directory_manifests_size = optional(string, "10M")
    application_tree_shard_size  = optional(number, 100)
    reconciliation_timeout       = optional(string, "180s")
    reconciliation_jitter        = optional(string, "60s")
    glob_cache_size              = optional(number, 10000)
  })
  default = {}
}

variable "resources" {
  description = <<-EOT
    Requests and limits per component, and GOMEMLIMIT where the component is a Go service.

    This is a prerequisite of HA, not tuning. The chart ships `resources: {}` on 13 containers,
    and in HA mode it renders HorizontalPodAutoscalers targeting `type: Utilization` — a
    percentage OF THE REQUEST. With no request there is no denominator: the HPA reports
    <unknown>/50%, raises FailedGetResourceMetric, sets ScalingActive=False, and "HA" sits at
    one replica while looking configured.

    Second reason: with no requests every pod is QoS BestEffort, the first class evicted under
    DiskPressure — and repo-server clones git into an emptyDir on the node boot disk.

    gomemlimit should be 80-90% of memory_limit; upstream calls it "the single most effective
    OOM guard". Set null to omit the env var.
  EOT
  type = object({
    controller = optional(object({
      cpu_request    = optional(string, "500m")
      memory_request = optional(string, "1Gi")
      cpu_limit      = optional(string, "2000m")
      memory_limit   = optional(string, "2Gi")
      gomemlimit     = optional(string, "1750MiB")
    }), {})

    server = optional(object({
      cpu_request    = optional(string, "100m")
      memory_request = optional(string, "128Mi")
      cpu_limit      = optional(string, "500m")
      memory_limit   = optional(string, "256Mi")
      gomemlimit     = optional(string, "220MiB")
    }), {})

    repo_server = optional(object({
      cpu_request               = optional(string, "250m")
      memory_request            = optional(string, "256Mi")
      cpu_limit                 = optional(string, "1000m")
      memory_limit              = optional(string, "1Gi")
      gomemlimit                = optional(string, "900MiB")
      ephemeral_storage_request = optional(string, "2Gi")
      ephemeral_storage_limit   = optional(string, "8Gi")
    }), {})

    application_set = optional(object({
      cpu_request    = optional(string, "100m")
      memory_request = optional(string, "128Mi")
      cpu_limit      = optional(string, "500m")
      memory_limit   = optional(string, "256Mi")
      gomemlimit     = optional(string, "220MiB")
    }), {})

    redis = optional(object({
      cpu_request    = optional(string, "100m")
      memory_request = optional(string, "128Mi")
      cpu_limit      = optional(string, "500m")
      memory_limit   = optional(string, "512Mi")
    }), {})

    sentinel = optional(object({
      cpu_request    = optional(string, "60m")
      memory_request = optional(string, "96Mi")
      cpu_limit      = optional(string, "200m")
      memory_limit   = optional(string, "256Mi")
    }), {})

    haproxy = optional(object({
      cpu_request    = optional(string, "100m")
      memory_request = optional(string, "128Mi")
      cpu_limit      = optional(string, "300m")
      memory_limit   = optional(string, "256Mi")
    }), {})

    sidecar = optional(object({
      cpu_request    = optional(string, "25m")
      memory_request = optional(string, "32Mi")
      cpu_limit      = optional(string, "100m")
      memory_limit   = optional(string, "128Mi")
    }), {})
  })
  default = {}
}

variable "repo_server_emptydir_size_limit" {
  description = <<-EOT
    sizeLimit on repo-server's emptyDir. Every emptyDir in the chart ships `sizeLimit: ""`, so
    nothing bounds git clone growth on the node's boot disk. Upstream's alternative for large
    repositories is a real volume — reachable through var.values_yaml (`repoServer.existingVolumes`).

    Set null to leave unbounded.
  EOT
  type        = string
  default     = "8Gi"
}

variable "hostname" {
  description = <<-EOT
    Public hostname. Becomes global.domain and the certificate's domain. Required when ingress
    is enabled. Google-managed certificates cap a domain at 63 characters and support no wildcards.

    Leave null to install with no ingress at all — a legitimate first install, reachable by
    `kubectl port-forward`, which decouples the deployment from the DNS lead time.

    Still required in ephemeral-IP mode. The chart always emits a host rule
    (`- host: {{ .Values.server.ingress.hostname | default .Values.global.domain }}`), so an
    Ingress with no hostname needs global.domain blanked, which in turn renders a broken `url`
    in argocd-cm. Before DNS resolves, reach it by sending the header instead:
      curl -H "Host: <hostname>" http://<ingress_ip>/
  EOT
  type        = string
  default     = null

  validation {
    condition     = var.hostname == null || can(regex("^[a-z0-9.-]{1,63}$", coalesce(var.hostname, "x")))
    error_message = "hostname must be lowercase DNS characters and at most 63 characters: Google-managed certificates reject anything longer."
  }
}

variable "ingress" {
  description = <<-EOT
    GCE ingress with TLS to the backend. `server.insecure` stays unset, so traffic between the
    load balancer and the pods is encrypted — better than the chart's own documented GKE recipe,
    which uses cleartext with `server.insecure: true`.

    ⚠ health_check.type must be HTTPS, NOT HTTP2. This was HTTP2 until 2026-08-25 and it did not
    work: three endpoints reported UNHEALTHY while every ordinary curl to the pods returned 200.

    Measured against the live pods, not inferred:
      ALPN offered [h2, http/1.1]  -> argocd-server selects http/1.1
      ALPN offered [h2] only       -> selects h2, opens the session, never answers GET /healthz

    argocd-server PREFERS http/1.1 when a client offers both, which is what GCP's health checker
    and every real client do. On that port h2 is reserved for gRPC — cmux routes h2 to the gRPC
    server and http/1.1 to the REST/UI server — so a plain HTTP/2 GET to /healthz is never
    answered. Both paths fail, which is why the backend can never go healthy.

    ⚠ The same reasoning applies to the Service's app-protocols annotation: HTTP2 there makes the
    load balancer speak h2 to the backend, so REAL TRAFFIC fails too, not only probes.

    The cost of HTTPS instead of HTTP2 is native gRPC: the CLI needs `argocd --grpc-web`, and
    `argocd app diff --local --server-side-generate` does not work over gRPC-Web. That reverses
    the "Option 2 — native gRPC" decision of 2026-08-20, on evidence.

    Still true, and the reason HTTP was never an option: with backend TLS on, argocd-server
    answers CLEARTEXT http with a 307 on every path including /healthz, and GCP health checks
    accept only 200. So `HTTP` gives an unhealthy backend just as surely as `HTTP2` does.
  EOT
  type = object({
    enabled            = optional(bool, false)
    ingress_class_name = optional(string, "gce")

    backend_config_name = optional(string, null)

    annotations = optional(map(string), {})

    health_check = optional(object({
      check_interval_sec  = optional(number, 30)
      timeout_sec         = optional(number, 5)
      healthy_threshold   = optional(number, 1)
      unhealthy_threshold = optional(number, 2)
      type                = optional(string, "HTTPS")
      request_path        = optional(string, "/healthz")
      port                = optional(number, 8080)
    }), {})

    backend_timeout_sec = optional(number, 3600)

    redirect_to_https = optional(bool, null)
  })
  default = {}

  validation {
    condition     = !var.ingress.enabled || var.hostname != null
    error_message = "hostname must be set when ingress.enabled is true: it becomes global.domain and the certificate's domain."
  }

  validation {
    condition     = !var.ingress.enabled || contains(["HTTPS", "HTTP2"], var.ingress.health_check.type)
    error_message = "ingress.health_check.type must be HTTPS for a TLS backend. HTTP hits argocd-server's 307 redirect; HTTP2 is never answered on /healthz because argocd-server reserves h2 for gRPC and prefers http/1.1 in ALPN — both leave the backend UNHEALTHY. HTTP2 remains accepted only for a caller who has proved it works in their own setup."
  }

  validation {
    condition = (
      var.ingress.redirect_to_https != true
      || var.frontend.certificate_mode != "none"
      || contains(keys(var.ingress.annotations), "ingress.gcp.kubernetes.io/pre-shared-cert")
    )
    error_message = "redirect_to_https cannot be forced on with certificate_mode = \"none\": every request would be redirected to a port serving no certificate. Leave it null to have it follow the certificate."
  }
}

variable "frontend" {
  description = <<-EOT
    The address and certificate the Ingress binds to. A GCE external Ingress provisions a GLOBAL
    external Application Load Balancer: it will not bind a regional address, and global addresses
    are Premium network tier only.

    ## Address

    | create_global_address | global_address_name | Result                                    |
    |-----------------------|---------------------|-------------------------------------------|
    | true (default)        | null                | Reserves <release>-<env>-ip and binds it   |
    | true                  | "my-ip"             | Reserves "my-ip" and binds it              |
    | false                 | "their-ip"          | Binds an address owned elsewhere           |
    | false                 | null                | **EPHEMERAL** — GKE assigns a temporary IP |

    EPHEMERAL exists for the window before a static IP is granted. The address is not in
    Terraform state (read `output.ingress_ip`), GKE releases it whenever the forwarding rule is
    deleted, and switching to a static address later may change it again — Google's GKE
    documentation: "if you modify an existing Ingress to use a static IP address instead of an
    ephemeral IP address, GKE might change the IP address of the load balancer when GKE
    re-creates the forwarding rule." To avoid a second DNS change, reserve the address you
    already have BY VALUE first:
      gcloud compute addresses create <name> --global --addresses <current-ip>

    ## Certificate — `certificate_mode`

    | Mode         | What happens                                                                |
    |--------------|-----------------------------------------------------------------------------|
    | `managed`    | Creates a google_compute_managed_ssl_certificate. Google validates it by DNS, so it stays in PROVISIONING until the A record resolves to this load balancer. |
    | `pre_shared` | Binds an existing GCP SSL certificate by `certificate_name`. Creates nothing. |
    | `secret`     | Reads PEM material from Secret Manager and writes a `kubernetes.io/tls` Secret, bound through the Ingress `spec.tls`. See var.certificate_secret_manager. |
    | `none`       | No certificate. The front end serves plain HTTP and the HTTPS redirect defaults off. |

    `secret` is the pattern already used by Voxel51 in agco-ai-platform: a CA-issued certificate
    held in Secret Manager rather than one Google issues. Its advantage here is ordering — a
    CA-issued certificate is valid the moment it is installed, so the Ingress serves HTTPS
    immediately instead of waiting on DNS to validate.

    ⚠ In `secret` mode the certificate is bound through `server.ingress.extraTls`, NOT
    `server.ingress.tls`. The chart hardcodes `secretName: argocd-server-tls` under the latter —
    which is the same Secret argocd-server uses for its own backend TLS, and which the server
    self-populates when absent. Pointing the front end at it would race with that.

    deletion_policy on a created address is PREVENT: recreating it yields a new IP, which
    invalidates DNS and any certificate bound to it.

    Nothing here is created when var.ingress.enabled is false.
  EOT
  type = object({
    create_global_address = optional(bool, true)
    global_address_name   = optional(string, null)

    address_deletion_policy = optional(string, "PREVENT")

    certificate_mode = optional(string, "managed")
    certificate_name = optional(string, null)
    tls_secret_name  = optional(string, null)
  })
  default = {}

  validation {
    condition     = contains(["PREVENT", "ABANDON", "DELETE"], var.frontend.address_deletion_policy)
    error_message = "frontend.address_deletion_policy must be PREVENT, ABANDON or DELETE."
  }

  validation {
    condition     = contains(["managed", "pre_shared", "secret", "none"], var.frontend.certificate_mode)
    error_message = "frontend.certificate_mode must be managed, pre_shared, secret or none."
  }

  validation {
    condition     = var.frontend.certificate_mode != "pre_shared" || var.frontend.certificate_name != null
    error_message = "frontend.certificate_name is required with certificate_mode = \"pre_shared\": there is nothing to bind otherwise."
  }
}

variable "certificate_secret_manager" {
  description = <<-EOT
    Where to read PEM material for `certificate_mode = "secret"`. Ignored in every other mode.

    Mirrors what agco-ai-platform does for Voxel51: the leaf certificate and the issuing CA chain
    are stored as separate Secret Manager secrets and concatenated, because a browser needs the
    full chain and Secret Manager holds them apart.

      certificate_secret_manager = {
        certificate_secret = "agco-dt-aiplatform-crt-pubkey"
        ca_secret          = "agco-dt-aiplatform-DigiCertCA"
        private_key_secret = "agco-dt-aiplatform-pvtkey"
        project            = "prj-t-ai-voxel51-ep7n"
      }

    ⚠ `project` defaults to var.project. If the secrets live in another project — which they do
    today, they were created alongside Voxel51 — the deployer service account needs
    roles/secretmanager.secretAccessor on each secret in THAT project. A missing grant surfaces
    at apply as a permission error on the data source, before anything is created.

    ⚠ The certificate must cover the hostname. Check before relying on it:
      gcloud secrets versions access latest --secret=<certificate_secret> --project=<project> \
        | openssl x509 -noout -text | grep -A1 "Subject Alternative Name"

    ca_secret may be null if the certificate_secret already contains the full chain.
  EOT
  type = object({
    certificate_secret = string
    private_key_secret = string
    ca_secret          = optional(string, null)
    project            = optional(string, null)
    version            = optional(string, "latest")
  })
  default = null

  # certificate_mode = "secret" reads three Secret Manager secrets through this object. Without it
  # the data sources dereference a null and emit three copies of "Attempt to get attribute from
  # null value" pointing at data.tf, which says nothing about what the caller got wrong.
  #
  # Cross-variable validation needs Terraform 1.9, which versions.tf already requires.
  validation {
    condition = (
      var.frontend.certificate_mode != "secret"
      || (
        var.certificate_secret_manager != null
        && try(var.certificate_secret_manager.certificate_secret, null) != null
        && try(var.certificate_secret_manager.private_key_secret, null) != null
      )
    )
    error_message = "frontend.certificate_mode = \"secret\" requires certificate_secret_manager with certificate_secret and private_key_secret set."
  }

}

variable "gcp_service_account" {
  description = <<-EOT
    Workload Identity GSA, annotated onto the controller, server and repo-server Kubernetes
    service accounts.

    Both controller AND server are named by upstream for external-cluster access: the server
    needs it to render pod logs in the UI. Annotate only the controller and the UI half-works
    in a way nobody connects back to IAM.

    Null skips the annotations entirely.
  EOT
  type        = string
  default     = null
}

variable "admin_password_bcrypt" {
  description = <<-EOT
    bcrypt hash of the local admin password (configs.secret.argocdServerAdminPassword).

    Generate out of band — bcrypt() in HCL is non-deterministic and would rewrite the secret on
    every plan:
      htpasswd -nbBC 10 "" "$PWD" | tr -d ':\n' | sed 's/$2y/$2a/'

    Null on a first install: the chart then generates one into argocd-initial-admin-secret.

    Upstream: updating the password revokes all existing admin tokens immediately. And note
    `argocd account update-password` writes to argocd-secret, which Helm also manages, so the
    next upgrade reverts it — manage the hash here, or set configs.secret.createSecret false
    through values_yaml and own the Secret externally. Pick one.
  EOT
  type        = string
  default     = null
  sensitive   = true
}

variable "admin_password_mtime" {
  description = "configs.secret.argocdServerAdminPasswordMtime, RFC3339. Bump whenever the hash changes."
  type        = string
  default     = null
}

variable "admin_enabled" {
  description = <<-EOT
    Keep the local admin account. Upstream calls admin a superuser that bypasses RBAC entirely;
    set false once SSO is live and named accounts exist.
  EOT
  type        = bool
  default     = true
}

variable "anonymous_enabled" {
  description = "users.anonymous.enabled. Off."
  type        = bool
  default     = false
}

variable "rbac" {
  description = <<-EOT
    Global RBAC (argocd-rbac-cm).

    default_policy is "" and not "role:readonly" on purpose. Upstream rbac.md, verbatim: "All
    authenticated users get at least the permissions granted by the default policies. This
    access cannot be blocked by a deny rule." On a cluster holding credentials for every other
    cluster, blanket read must be a decision, not a default.

    policy_csv ships role definitions but NO group bindings. Entra emits group object IDs, not
    display names, and a `g,` line naming a display name silently does nothing — upstream's own
    rule is that a group must be bound to a role with `g,` BEFORE any `p,` line for it applies.

    Validate any change with:  argocd admin settings rbac validate --policy-file <file>
  EOT
  type = object({
    default_policy = optional(string, "")
    scopes         = optional(string, "[groups]")
    match_mode     = optional(string, "glob")
    policy_csv = optional(string, <<-CSV
      p, role:platform-admin, applications, *, */*, allow
      p, role:platform-admin, applicationsets, *, */*, allow
      p, role:platform-admin, clusters, *, *, allow
      p, role:platform-admin, projects, *, *, allow
      p, role:platform-admin, repositories, *, *, allow
      p, role:platform-admin, accounts, *, *, allow
      p, role:platform-admin, certificates, *, *, allow
      p, role:platform-admin, gpgkeys, *, *, allow
      p, role:platform-admin, logs, get, */*, allow
      p, role:platform-admin, exec, create, */*, allow

      p, role:viewer, applications, get, */*, allow
      p, role:viewer, projects, get, *, allow
      p, role:viewer, repositories, get, *, allow
      p, role:viewer, logs, get, */*, allow

      p, role:ci, applications, get, */*, allow
      p, role:ci, applications, sync, */*, allow
    CSV
    )
  })
  default = {}
}

variable "managed_clusters" {
  description = <<-EOT
    Remote clusters this instance manages (chart key configs.clusterCredentials). The chart
    renders one Secret per entry AND applies the mandatory
    `argocd.argoproj.io/secret-type: cluster` label itself — verified in
    templates/argocd-configs/cluster-secrets.yaml. Without that label the Secret is inert and
    `argocd cluster list` shows only in-cluster, with no error anywhere.

    For GKE, `config` uses the exec provider so the token comes from Workload Identity rather
    than a static bearer token:

      config = {
        execProviderConfig = {
          command    = "argocd-k8s-auth"
          args       = ["gcp"]
          apiVersion = "client.authentication.k8s.io/v1beta1"
        }
        tlsClientConfig = { insecure = false, caData = "<base64 CA>" }
      }

    Verify with `argocd cluster list` — that is the only proof the whole chain works.
  EOT
  type        = any
  default     = {}
}

variable "repository_credentials" {
  description = <<-EOT
    Credential templates matched by URL prefix (chart key configs.credentialTemplates). Argo CD
    picks the longest matching prefix, so one entry for the org covers every repository under it.

    GitHub App is preferred over a deploy key — org-scoped, rotatable, auditable:
      { url = "https://github.com/AGCO-AI-Platform-Engineering"
        githubAppID = "..." , githubAppInstallationID = "...", githubAppPrivateKey = "..." }

    Sensitive: rendered into its own values document so the rest of the values stay readable in
    a plan.
  EOT
  type        = any
  default     = {}
  sensitive   = true
}

variable "repository_credentials_secret" {
  description = <<-EOT
    GitHub App credentials for the repositories Argo CD deploys from, with the private key read
    from Secret Manager rather than passed in.

    Same pattern as `sso` and `certificate_secret_manager`: `private_key_secret` is a secret NAME,
    so the key is absent from the terragrunt unit, from the repository and from plan output. Use
    this in preference to `repository_credentials`, which takes the key as a literal value and
    therefore puts it in whatever file supplies it.

    `url` is matched by PREFIX and Argo CD takes the longest match, so one entry for the
    organisation covers every repository under it.

    The deployer service account needs roles/secretmanager.secretAccessor on the secret, or apply
    fails on the data source before anything is created.

    ⚠ The key still reaches Terraform state, as every value passed to a helm release does. See the
    note on `sso`.

    Example:
      repository_credentials_secret = {
        url                        = "https://github.com/AGCO-AI-Platform-Engineering"
        github_app_id              = "4495990"
        github_app_installation_id = "12345678"
        private_key_secret         = "agco-dt-aiplatform-tst-argocd-github-app"
      }
  EOT

  type = object({
    url                        = string
    github_app_id              = string
    github_app_installation_id = string
    private_key_secret         = string
    secret_project             = optional(string, null)
    secret_version             = optional(string, "latest")
  })

  default = null
}

variable "repositories" {
  description = "Repositories registered up front (chart key configs.repositories). Credentials come from repository_credentials by URL prefix."
  type        = any
  default     = {}
}

variable "metrics_enabled" {
  description = <<-EOT
    Expose each component's metrics port. serviceMonitor is held FALSE unconditionally: these
    clusters run Google Managed Prometheus, whose CRDs are podmonitorings and
    clusterpodmonitorings — there is no ServiceMonitor CRD at all, so one would be an object
    nothing watches.

    Enabling metrics is still correct: it exposes the container port, which is what
    PodMonitoring selects. Deliver the PodMonitoring resources through var.extra_objects.
    Upstream ports: controller 8082, server 8083, repo-server 8084, applicationset 8080.
  EOT
  type        = bool
  default     = true
}

variable "log_format" {
  description = "global.logging.format. `json` so Cloud Logging parses fields instead of storing one opaque textPayload."
  type        = string
  default     = "json"

  validation {
    condition     = contains(["json", "text"], var.log_format)
    error_message = "log_format must be json or text."
  }
}

variable "log_level" {
  description = "global.logging.level."
  type        = string
  default     = "info"
}

variable "sso" {
  description = <<-EOT
    Microsoft Entra ID via DIRECT OIDC. Leave null for local-admin-only.

    dex stays disabled — this configures `oidc.config` in argocd-cm, which argocd-server reads
    natively. The dex connector path is a different thing and is not used here.

    ⚠ `client_secret_secret` is a Secret Manager secret NAME, not a value. The module reads it with
    a data source (same pattern as certificate_secret_manager), so the secret is absent from the
    terragrunt unit, from the repository and from plan output. The deployer service account needs
    roles/secretmanager.secretAccessor on it, or apply fails on the data source before anything is
    created.

    ⚠ It IS written to the Terraform state file, by the data source read and again by the helm
    release values, and `sensitive` does not change that — it suppresses plan and CLI output only.
    Treat the state bucket as holding this credential. Keeping it out of state would mean not
    managing it with Terraform at all, for example an external secrets operator reading Secret
    Manager directly from the cluster.

    The rendered `oidc.config` references the secret indirectly as `$oidc.azure.clientSecret`;
    the value itself lands in argocd-secret via configs.secret.extra, never in the ConfigMap.

    Entra specifics that are easy to get wrong, all verified against the live app registrations
    on 2026-08-25:
      - issuer MUST carry the /v2.0 suffix
      - the redirect URI is <hostname>/auth/callback — NOT /api/dex/callback
      - ⛔ `groups` must NOT be in requested_scopes. Entra has no such SCOPE: the /token exchange
        fails with AADSTS650053 "asked for scope 'groups' that doesn't exist on the resource
        00000003-0000-0000-c000-000000000000". The group CLAIM comes from the app registration's
        groupMembershipClaims (ApplicationGroup here), not from a scope request. `groups` IS a
        valid scope on Okta/Keycloak/Google — Entra is the exception, and this module got it
        wrong until 2026-08-25.
      - RBAC binds Entra GROUP OBJECT IDs (GUIDs), not display names
      - if the app sets groupMembershipClaims = ApplicationGroup, only groups ASSIGNED to the
        application are emitted; an unassigned group is silently absent from the token

    Example:
      sso = {
        issuer               = "https://login.microsoftonline.com/<tenant-id>/v2.0"
        client_id            = "<application-client-id>"
        client_secret_secret = "agco-dt-aiplatform-tst-argocd-sso-secret"
      }
  EOT

  type = object({
    issuer               = string
    client_id            = string
    client_secret_secret = string
    secret_project       = optional(string, null)
    secret_version       = optional(string, "latest")
    display_name         = optional(string, "Microsoft Entra ID")
    requested_scopes     = optional(list(string), ["openid", "profile", "email"])
    logout_redirect_url  = optional(string, null)
  })

  default = null

  validation {
    condition     = var.sso == null || can(regex("/v2\\.0$", var.sso.issuer))
    error_message = "sso.issuer must end in /v2.0 — the v1 endpoint does not emit the claims Argo CD expects."
  }

  validation {
    condition     = var.sso == null ? true : !contains(var.sso.requested_scopes, "groups")
    error_message = "sso.requested_scopes must NOT include \"groups\". Entra has no such scope and rejects the whole token exchange with AADSTS650053, so login fails at the callback. The group claim comes from the app registration's groupMembershipClaims, which must be set to ApplicationGroup or All. Note rbac.scopes is a DIFFERENT setting and must stay [groups] — that is the claim Argo CD matches on."
  }
}

variable "network_policy" {
  description = <<-EOT
    Namespace network isolation.

    `default_deny_ingress` renders a deny-all NetworkPolicy with an **empty podSelector**, so it
    covers EVERY pod in the namespace — including the redis-ha subchart's. The argo-cd chart ships
    allow-policies for its own four components only (controller, applicationset-controller,
    repo-server, server), so with the deny on and nothing else, redis and haproxy are isolated with
    no rule admitting them.

    ⚠ This bit us on 2026-08-24. Symptoms, in case they recur: redis replicas stall at
    `Startup probe failed: role=slave; repl=connecting`, the StatefulSet never leaves 1/3, and every
    component logs `dial tcp <haproxy-clusterip>:6379: i/o timeout`. The install then burns its full
    Helm timeout and fails with `context deadline exceeded`.

    When `default_deny_ingress` is true this module renders the missing policies itself — see
    `local.subchart_network_policies` in locals.tf. Setting it false is also viable: NetworkPolicy is
    additive, so the four components keep their own isolation either way; only redis and haproxy
    become reachable from anything in the namespace.
  EOT

  type = object({
    create               = optional(bool, true)
    default_deny_ingress = optional(bool, true)
  })

  default = {}
}

variable "additional_tls_secrets" {
  description = <<-EOT
    Extra namespaces that should receive a copy of the same Ingress TLS material, keyed by
    namespace with the Secret name as the value. Only used when certificate_mode is "secret".

    An Ingress can only reference a TLS Secret in its own namespace, so an application Argo CD
    deploys elsewhere -- Grafana in `monitoring`, say -- cannot reuse the one created for Argo
    CD. Rather than stand up a second module to read the same three Secret Manager entries,
    this materialises the certificate the module has already fetched into the namespaces that
    need it.

    create_namespace defaults to true. The namespace is otherwise created by whatever syncs the
    workload -- an Argo CD Application with CreateNamespace=true, for instance -- which happens
    after Terraform runs, so an ungated Secret would fail on a rebuild against a namespace that
    does not exist yet.

    ⚠ Rotating the certificate replaces every copy. All of them are in Terraform state, as any
    value passed to a resource is.

    Example:
      additional_tls_secrets = {
        monitoring = { secret_name = "grafana-ingress-tls" }
      }
  EOT

  type = map(object({
    secret_name      = string
    create_namespace = optional(bool, true)
  }))

  default = {}
}

variable "additional_secrets" {
  description = <<-EOT
    Opaque Secrets assembled from Secret Manager and written into other namespaces. The home
    for a credential that an application Argo CD deploys needs, but that Argo CD itself cannot
    fetch: Argo CD renders manifests from git and has no path to Secret Manager, while
    Terraform does. Grafana's Entra client secret is the first case.

    Keyed by an arbitrary identifier. `data` maps the key inside the Kubernetes Secret to the
    NAME of a Secret Manager secret; the value is read here so it reaches the cluster without
    appearing in a terragrunt unit, a git repository or a plan diff.

    ⚠ This does NOT create the namespace, deliberately. Argo CD owns `monitoring` -- it creates
    it through an Application's CreateNamespace=true -- and an owner that can create it can also
    delete it, which on an `enabled = false` teardown would take the whole observability stack
    with it. The namespace must therefore already exist when this applies. On a rebuild from
    nothing, Terraform runs before Argo CD has synced anything, so expect to apply twice: once
    to install Argo CD, then again once the namespace exists.

    ⚠ The value is in Terraform state, as any value passed to a resource is. What this avoids is
    the value being in git.

    Example:
      additional_secrets = {
        grafana_sso = {
          namespace   = "monitoring"
          secret_name = "grafana-sso"
          data = {
            GF_AUTH_AZUREAD_CLIENT_SECRET = "agco-dt-aiplatform-tst-grafana-sso-secret"
          }
        }
      }
  EOT

  type = map(object({
    namespace      = string
    secret_name    = string
    data           = map(string)
    secret_project = optional(string)
    secret_version = optional(string, "latest")
  }))

  default = {}

  validation {
    condition     = alltrue([for k, v in var.additional_secrets : length(v.data) > 0])
    error_message = "Every entry in additional_secrets must define at least one key in `data`; an empty Secret is never what the caller meant."
  }
}

variable "extra_objects" {
  description = <<-EOT
    Raw manifests rendered into the release (chart key extraObjects). The home for AppProjects
    and the PodMonitoring resources. Cluster and repository Secrets do NOT belong here — the
    chart has first-class values for those, and they get the required labels automatically.
  EOT
  type        = any
  default     = []
}

variable "extra_params" {
  description = "Additional configs.params entries, merged over the module's. Values are strings."
  type        = map(string)
  default     = {}
}

variable "extra_cm" {
  description = "Additional configs.cm entries, merged over the module's. Values must be strings."
  type        = map(string)
  default     = {}
}

variable "values_yaml" {
  description = <<-EOT
    Raw YAML merged last, after everything this module computes. The escape hatch for chart keys
    the module does not model.

    Helm merges maps, so a partial override of a nested block is safe — with one trap: replacing
    the whole `redis-ha:` block rather than merging into it drops the parent chart's
    `persistentVolume.enabled: false` override and resurrects three 10Gi PVCs.
  EOT
  type        = string
  default     = ""
}
