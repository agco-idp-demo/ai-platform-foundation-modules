locals {
  # Kubernetes service accounts as Workload Identity Federation principals, so a pod reaches the
  # bucket without a Google service account. Keyed by role, project, namespace and service
  # account, which are all known at plan time.
  workload_identity_members = {
    for access in var.workload_identity_access :
    "${access.role} ${coalesce(access.cluster_project_id, var.project_id)}/${access.namespace}/${access.service_account}" => {
      role = access.role
      member = format(
        "principal://iam.googleapis.com/projects/%s/locations/global/workloadIdentityPools/%s.svc.id.goog/subject/ns/%s/sa/%s",
        data.google_project.workload_identity[coalesce(access.cluster_project_id, var.project_id)].number,
        coalesce(access.cluster_project_id, var.project_id),
        access.namespace,
        access.service_account,
      )
    }
  }

  # Keyed by role and member so adding or removing one binding leaves the others in place.
  iam_members = merge(
    { for binding in var.iam_members : "${binding.role} ${binding.member}" => binding },
    local.workload_identity_members,
  )
}
