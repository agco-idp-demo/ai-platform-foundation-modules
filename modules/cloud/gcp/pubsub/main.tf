# Pub/Sub topic with its subscriptions, optional schema, optional dead-letter topic, and publisher access. See README.md.

locals {
  create_dead_letter     = var.dead_letter_max_delivery_attempts != null
  dead_letter_topic_name = "${var.topic_name}-dead-letter"
}

resource "google_pubsub_schema" "schema" {
  count = var.schema == null ? 0 : 1

  project    = var.project_id
  name       = "${var.topic_name}-schema"
  type       = var.schema.type
  definition = var.schema.definition
}

resource "google_pubsub_topic" "topic" {
  project                    = var.project_id
  name                       = var.topic_name
  labels                     = var.labels
  kms_key_name               = var.kms_key_name == "" ? null : var.kms_key_name
  message_retention_duration = var.message_retention_duration

  dynamic "message_storage_policy" {
    for_each = length(var.message_storage_regions) > 0 ? [1] : []
    content {
      allowed_persistence_regions = var.message_storage_regions
    }
  }

  dynamic "schema_settings" {
    for_each = var.schema == null ? [] : [1]
    content {
      schema   = google_pubsub_schema.schema[0].id
      encoding = var.schema.encoding
    }
  }
}

resource "google_pubsub_topic_iam_member" "publishers" {
  for_each = toset(var.publishers)

  project = var.project_id
  topic   = google_pubsub_topic.topic.name
  role    = "roles/pubsub.publisher"
  member  = each.value
}

resource "google_pubsub_subscription" "subscriptions" {
  for_each = var.subscriptions

  project                    = var.project_id
  name                       = each.key
  topic                      = google_pubsub_topic.topic.id
  labels                     = var.labels
  filter                     = each.value.filter
  ack_deadline_seconds       = each.value.ack_deadline_seconds
  message_retention_duration = each.value.message_retention_duration
  retain_acked_messages      = false

  expiration_policy {
    ttl = ""
  }

  retry_policy {
    minimum_backoff = each.value.minimum_backoff
    maximum_backoff = each.value.maximum_backoff
  }

  dynamic "push_config" {
    for_each = each.value.push_endpoint == null ? [] : [1]
    content {
      push_endpoint = each.value.push_endpoint

      oidc_token {
        service_account_email = each.value.oidc_service_account_email
        audience              = coalesce(each.value.audience, regex("^https://[^/?#]+", each.value.push_endpoint))
      }
    }
  }

  dynamic "dead_letter_policy" {
    for_each = local.create_dead_letter ? [1] : []
    content {
      dead_letter_topic     = google_pubsub_topic.dead_letter[0].id
      max_delivery_attempts = var.dead_letter_max_delivery_attempts
    }
  }
}

resource "google_pubsub_topic" "dead_letter" {
  count = local.create_dead_letter ? 1 : 0

  project                    = var.project_id
  name                       = local.dead_letter_topic_name
  labels                     = var.labels
  kms_key_name               = var.kms_key_name == "" ? null : var.kms_key_name
  message_retention_duration = var.message_retention_duration

  dynamic "message_storage_policy" {
    for_each = length(var.message_storage_regions) > 0 ? [1] : []
    content {
      allowed_persistence_regions = var.message_storage_regions
    }
  }
}

resource "google_pubsub_subscription" "dead_letter" {
  count = local.create_dead_letter ? 1 : 0

  project                    = var.project_id
  name                       = local.dead_letter_topic_name
  topic                      = google_pubsub_topic.dead_letter[0].id
  labels                     = var.labels
  ack_deadline_seconds       = 60
  message_retention_duration = "604800s"
  retain_acked_messages      = false

  expiration_policy {
    ttl = ""
  }

  lifecycle {
    precondition {
      condition     = !contains(keys(var.subscriptions), local.dead_letter_topic_name)
      error_message = "The subscription name ${local.dead_letter_topic_name} is reserved for the dead-letter subscription while dead_letter_max_delivery_attempts is set. Rename that entry in subscriptions."
    }
  }
}

resource "google_project_service_identity" "pubsub" {
  count    = local.create_dead_letter ? 1 : 0
  provider = google-beta

  project = var.project_id
  service = "pubsub.googleapis.com"
}

resource "google_pubsub_topic_iam_member" "dead_letter_publisher" {
  count = local.create_dead_letter ? 1 : 0

  project = var.project_id
  topic   = google_pubsub_topic.dead_letter[0].name
  role    = "roles/pubsub.publisher"
  member  = "serviceAccount:${google_project_service_identity.pubsub[0].email}"
}

resource "google_pubsub_subscription_iam_member" "dead_letter_subscriber" {
  for_each = local.create_dead_letter ? var.subscriptions : {}

  project      = var.project_id
  subscription = google_pubsub_subscription.subscriptions[each.key].name
  role         = "roles/pubsub.subscriber"
  member       = "serviceAccount:${google_project_service_identity.pubsub[0].email}"
}
