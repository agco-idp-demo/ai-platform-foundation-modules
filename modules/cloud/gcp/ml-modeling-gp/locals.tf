# Copyright 2026 Google. This software is provided as-is, without warranty or
# representation for any use or purpose. Your use of it is subject to your
# agreement with Google.

locals {
  _resolved_tenant_namespace = trimspace(var.tenant_namespace) != "" ? trimspace(var.tenant_namespace) : "workspace-${var.project_id}"

  # Normalise the list-of-objects into a map keyed by account_id, resolving ksa_name to account_id when empty
  # and defaulting allow_self_act_as to true for ml-modeling-sa.
  _service_accounts_map = {
    for sa_config in var.service_accounts : sa_config.account_id => merge(sa_config, {
      ksa_name                        = coalesce(sa_config.ksa_name, sa_config.account_id)
      create_service_account          = coalesce(sa_config.create_service_account, true)
      allow_self_act_as               = coalesce(sa_config.allow_self_act_as, sa_config.account_id == "ml-modeling-sa")
      github_wif_repositories         = distinct([for r in coalesce(sa_config.github_wif_repositories, []) : trimspace(r)])
      github_wif_allowed_environments = distinct([for e in coalesce(sa_config.github_wif_allowed_environments, []) : trimspace(e)])
      impersonators                   = distinct([for m in coalesce(sa_config.impersonators, []) : trimspace(m)])
    })
  }

  # Service accounts managed (created) by this module vs. pre-created in Path 1a (create_service_account = false).
  _managed_service_accounts_map = {
    for sa_key, sa_config in local._service_accounts_map : sa_key => sa_config
    if sa_config.create_service_account
  }

  # Construct SA emails from .account_id (known at plan time on both hashicorp/google v5.x and v6.x)
  # while preserving the per-instance dependency edge on google_service_account.sas[sa_key].
  _sa_emails = {
    for sa_key, sa_config in local._service_accounts_map :
    sa_key => sa_config.create_service_account ? "${google_service_account.sas[sa_key].account_id}@${var.project_id}.iam.gserviceaccount.com" : "${sa_key}@${var.project_id}.iam.gserviceaccount.com"
  }

  _sa_names = {
    for sa_key, sa_config in local._service_accounts_map :
    sa_key => "projects/${var.project_id}/serviceAccounts/${local._sa_emails[sa_key]}"
  }

  _sa_members = {
    for sa_key, sa_config in local._service_accounts_map :
    sa_key => "serviceAccount:${local._sa_emails[sa_key]}"
  }

  _sa_self_act_as_map = {
    for sa_key, sa_config in local._service_accounts_map : sa_key => sa_config
    if sa_config.allow_self_act_as
  }

  _sa_github_wif_bindings = {
    for binding in flatten([
      for sa_key, sa_config in local._service_accounts_map : [
        for repo in sa_config.github_wif_repositories : (
          length(sa_config.github_wif_allowed_environments) > 0
          ? [
            for env in sa_config.github_wif_allowed_environments : {
              key        = "${sa_key}:${repo}:env:${env}"
              account_id = sa_key
              repository = repo
              member     = "principal://iam.googleapis.com/projects/${trimspace(var.wif_project_number)}/locations/global/workloadIdentityPools/${trimspace(var.wif_pool_id)}/subject/repo:${repo}:environment:${env}"
            }
          ]
          : [
            {
              key        = "${sa_key}:${repo}"
              account_id = sa_key
              repository = repo
              member     = "principalSet://iam.googleapis.com/projects/${trimspace(var.wif_project_number)}/locations/global/workloadIdentityPools/${trimspace(var.wif_pool_id)}/attribute.repository/${repo}"
            }
          ]
        )
      ]
    ]) : binding.key => binding
  }

  _sa_impersonator_bindings = {
    for binding in flatten([
      for sa_key, sa_config in local._service_accounts_map : [
        for member in sa_config.impersonators : {
          key        = "${sa_key}:${member}"
          account_id = sa_key
          member     = member
        }
      ]
    ]) : binding.key => binding
  }

  _sa_permissions = flatten([
    for sa_config in var.service_accounts : [
      for role in sa_config.permissions : {
        key        = "${sa_config.account_id}-${role}"
        account_id = sa_config.account_id
        role       = role
      }
    ]
  ])

  _sa_permissions_map = {
    for permission in local._sa_permissions : permission.key => permission
  }

  _gke_hub_enabled = trimspace(var.gke_hub_project_id) != ""

  _workload_identity_members = {
    for sa_key, sa_config in local._service_accounts_map :
    sa_key => local._gke_hub_enabled ? "serviceAccount:${trimspace(var.gke_hub_project_id)}.svc.id.goog[${local._resolved_tenant_namespace}/${sa_config.ksa_name}]" : null
  }

  # Normalize and resolve per-integration references (target artifacts bucket,
  # workload runner SA, and GKE cluster accessor SA) for each entry in var.mlflow_integrations.
  _resolved_mlflow_configs = {
    for mlflow_key, mlflow_config in var.mlflow_integrations : mlflow_key => {
      # Pass through normalized configuration attributes and merge module + per-integration labels.
      central_sa_email     = trimspace(mlflow_config.central_sa_email)
      tracking_uri         = trimspace(mlflow_config.tracking_uri)
      secret_id            = mlflow_config.secret_id
      artifacts_bucket_key = mlflow_config.artifacts_bucket_key
      labels               = merge(var.labels, mlflow_config.labels)

      # Resolve the target model artifacts bucket name from an explicit override if provided,
      # otherwise look up the bucket managed in storage.tf via artifacts_bucket_key.
      resolved_artifacts_bucket_name = mlflow_config.artifacts_bucket_name != "" ? mlflow_config.artifacts_bucket_name : (
        contains(keys(var.storage_buckets), mlflow_config.artifacts_bucket_key) ? google_storage_bucket.buckets[mlflow_config.artifacts_bucket_key].name : null
      )
      has_artifacts_bucket = mlflow_config.artifacts_bucket_name != "" || contains(keys(var.storage_buckets), mlflow_config.artifacts_bucket_key)

      # Verify that the configured ML workload runner service account exists in var.service_accounts.
      has_ml_runner_sa = contains(keys(local._service_accounts_map), mlflow_config.ml_runner_sa_account_id)
      ml_runner_sa_id  = mlflow_config.ml_runner_sa_account_id

      # Resolve the GKE cluster accessor service account ID, automatically falling back from
      # the default "sa-shared-gke-accessor" to "sa-cluster-accessor" when the latter is used.
      resolved_cluster_accessor_sa_id = contains(keys(local._service_accounts_map), mlflow_config.cluster_accessor_sa_account_id) ? mlflow_config.cluster_accessor_sa_account_id : (
        mlflow_config.cluster_accessor_sa_account_id == "sa-shared-gke-accessor" && contains(keys(local._service_accounts_map), "sa-cluster-accessor") ? "sa-cluster-accessor" : mlflow_config.cluster_accessor_sa_account_id
      )
    }
  }

  # Select the first integration key alphabetically to populate the primary convenience outputs
  # (mlflow_artifact_root and mlflow_secret_id) when at least one integration is configured.
  _primary_mlflow_key = length(keys(local._resolved_mlflow_configs)) > 0 ? sort(keys(local._resolved_mlflow_configs))[0] : null

  # Resolve Voxel 51 cross-project raw-images GCS bucket bridge inputs.
  # Unwrap non-secret metadata fields via nonsensitive(); mongodb_secret.mongodb_uri remains sensitive.
  _voxel_bridge_enabled           = nonsensitive(var.voxel_integration.enabled)
  _trimmed_voxel_sa_email         = trimspace(nonsensitive(var.voxel_integration.sa_email))
  _trimmed_raw_images_bucket_key  = trimspace(nonsensitive(var.voxel_integration.raw_images_bucket_key))
  _trimmed_raw_images_bucket_name = trimspace(nonsensitive(var.voxel_integration.raw_images_bucket_name))

  _resolved_raw_images_bucket_name = (
    local._trimmed_raw_images_bucket_name != ""
    ? local._trimmed_raw_images_bucket_name
    : (
      contains(keys(var.storage_buckets), local._trimmed_raw_images_bucket_key)
      ? google_storage_bucket.buckets[local._trimmed_raw_images_bucket_key].name
      : null
    )
  )

  _fiftyone_enabled = nonsensitive(var.voxel_integration.mongodb_secret != null)

  # Resolve FiftyOne (Voxel51) MongoDB secret SA references when configured.
  # Only non-secret metadata fields are unwrapped via nonsensitive(); mongodb_uri remains sensitive.
  _fiftyone_resolved = local._fiftyone_enabled ? {
    secret_id        = nonsensitive(var.voxel_integration.mongodb_secret.secret_id)
    labels           = merge(var.labels, nonsensitive(var.voxel_integration.mongodb_secret.labels))
    ml_runner_sa_id  = nonsensitive(var.voxel_integration.mongodb_secret.ml_runner_sa_account_id)
    has_ml_runner_sa = contains(keys(local._service_accounts_map), nonsensitive(var.voxel_integration.mongodb_secret.ml_runner_sa_account_id))
    resolved_cluster_accessor_sa_id = contains(keys(local._service_accounts_map), nonsensitive(var.voxel_integration.mongodb_secret.cluster_accessor_sa_account_id)) ? nonsensitive(var.voxel_integration.mongodb_secret.cluster_accessor_sa_account_id) : (
      nonsensitive(var.voxel_integration.mongodb_secret.cluster_accessor_sa_account_id) == "sa-shared-gke-accessor" && contains(keys(local._service_accounts_map), "sa-cluster-accessor") ? "sa-cluster-accessor" : nonsensitive(var.voxel_integration.mongodb_secret.cluster_accessor_sa_account_id)
    )
  } : null

  # Resolve convenience staging bucket URL and ML runner SA email outputs.
  _staging_bucket_key = contains(keys(var.storage_buckets), "eu-mlops-staging") ? "eu-mlops-staging" : (
    contains(keys(var.storage_buckets), "staging") ? "staging" : null
  )

  _ml_runner_sa_key = contains(keys(local._service_accounts_map), "ml-modeling-sa") ? "ml-modeling-sa" : (
    local._primary_mlflow_key != null ? (
      local._resolved_mlflow_configs[local._primary_mlflow_key].has_ml_runner_sa ? local._resolved_mlflow_configs[local._primary_mlflow_key].ml_runner_sa_id : null
    ) : null
  )
}
