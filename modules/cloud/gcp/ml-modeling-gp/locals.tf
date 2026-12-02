# Copyright 2026 Google. This software is provided as-is, without warranty or
# representation for any use or purpose. Your use of it is subject to your
# agreement with Google.

locals {
  _resolved_tenant_namespace = trimspace(var.tenant_namespace) != "" ? trimspace(var.tenant_namespace) : "workspace-${var.project_id}"

  # Normalise the list-of-objects into a map keyed by account_id, resolving ksa_name to account_id when empty.
  _service_accounts_map = {
    for sa_config in var.service_accounts : sa_config.account_id => merge(sa_config, {
      ksa_name = coalesce(sa_config.ksa_name, sa_config.account_id)
    })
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
  _voxel_bridge_enabled           = var.voxel_integration.enabled
  _trimmed_voxel_sa_email         = trimspace(var.voxel_integration.sa_email)
  _trimmed_raw_images_bucket_key  = trimspace(var.voxel_integration.raw_images_bucket_key)
  _trimmed_raw_images_bucket_name = trimspace(var.voxel_integration.raw_images_bucket_name)

  _resolved_raw_images_bucket_name = (
    local._trimmed_raw_images_bucket_name != ""
    ? local._trimmed_raw_images_bucket_name
    : (
      contains(keys(var.storage_buckets), local._trimmed_raw_images_bucket_key)
      ? google_storage_bucket.buckets[local._trimmed_raw_images_bucket_key].name
      : null
    )
  )
}
