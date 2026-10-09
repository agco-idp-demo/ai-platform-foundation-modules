mock_provider "google" {}

mock_provider "google-beta" {
  mock_resource "google_project_service_identity" {
    defaults = {
      email = "service-123456789@gcp-sa-pubsub.iam.gserviceaccount.com"
    }
  }
}

variables {
  project_id = "test-project"
  topic_name = "test-events"
}

run "topic_only_creates_nothing_else" {
  command = plan

  assert {
    condition     = google_pubsub_topic.topic.name == "test-events"
    error_message = "The topic must be named topic_name."
  }

  assert {
    condition     = length(google_pubsub_subscription.subscriptions) == 0 && length(google_pubsub_topic.dead_letter) == 0 && length(google_pubsub_schema.schema) == 0 && length(google_project_service_identity.pubsub) == 0
    error_message = "Without subscriptions, schema or dead-lettering, only the topic is created."
  }

  assert {
    condition     = length(google_pubsub_topic.topic.message_storage_policy) == 0
    error_message = "No storage regions must emit no message_storage_policy block."
  }
}

run "push_subscription_sends_an_oidc_token" {
  command = plan

  variables {
    subscriptions = {
      "test-events-to-trigger" = {
        push_endpoint              = "https://trigger-123456789.europe-west3.run.app/events"
        oidc_service_account_email = "invoker@test-project.iam.gserviceaccount.com"
      }
    }
  }

  assert {
    condition     = google_pubsub_subscription.subscriptions["test-events-to-trigger"].push_config[0].push_endpoint == "https://trigger-123456789.europe-west3.run.app/events"
    error_message = "push_endpoint must reach the subscription."
  }

  assert {
    condition     = google_pubsub_subscription.subscriptions["test-events-to-trigger"].push_config[0].oidc_token[0].service_account_email == "invoker@test-project.iam.gserviceaccount.com"
    error_message = "The push must sign its token as oidc_service_account_email."
  }

  assert {
    condition     = google_pubsub_subscription.subscriptions["test-events-to-trigger"].push_config[0].oidc_token[0].audience == "https://trigger-123456789.europe-west3.run.app"
    error_message = "The audience must default to push_endpoint without its path, which is what Cloud Run checks."
  }

  assert {
    condition     = google_pubsub_subscription.subscriptions["test-events-to-trigger"].expiration_policy[0].ttl == ""
    error_message = "Subscriptions must never expire."
  }

  assert {
    condition     = google_pubsub_subscription.subscriptions["test-events-to-trigger"].ack_deadline_seconds == 60 && google_pubsub_subscription.subscriptions["test-events-to-trigger"].message_retention_duration == "604800s"
    error_message = "ack_deadline_seconds or message_retention_duration default changed."
  }

  assert {
    condition     = google_pubsub_subscription.subscriptions["test-events-to-trigger"].retry_policy[0].minimum_backoff == "10s" && google_pubsub_subscription.subscriptions["test-events-to-trigger"].retry_policy[0].maximum_backoff == "600s"
    error_message = "Retry backoff defaults changed."
  }

  assert {
    condition     = length(google_pubsub_subscription.subscriptions["test-events-to-trigger"].dead_letter_policy) == 0
    error_message = "Without dead-lettering, no dead_letter_policy block must be emitted."
  }
}

run "pull_subscription_and_overrides" {
  command = plan

  variables {
    message_storage_regions = ["europe-west3"]
    subscriptions = {
      "test-events-pull" = {
        filter               = "attributes.data_product = \"rework-history\""
        ack_deadline_seconds = 120
        audience             = "ignored-without-push"
      }
      "test-events-push" = {
        push_endpoint              = "https://trigger-123456789.europe-west3.run.app/events"
        oidc_service_account_email = "invoker@test-project.iam.gserviceaccount.com"
        audience                   = "https://custom-audience.example.com/events"
      }
      "test-events-push-root" = {
        push_endpoint              = "https://trigger-123456789.europe-west3.run.app"
        oidc_service_account_email = "invoker@test-project.iam.gserviceaccount.com"
      }
      "test-events-push-query" = {
        push_endpoint              = "https://trigger-123456789.europe-west3.run.app?source=pubsub"
        oidc_service_account_email = "invoker@test-project.iam.gserviceaccount.com"
      }
    }
  }

  assert {
    condition     = length(google_pubsub_subscription.subscriptions["test-events-pull"].push_config) == 0
    error_message = "A subscription without push_endpoint must be a pull subscription."
  }

  assert {
    condition     = google_pubsub_subscription.subscriptions["test-events-pull"].filter == "attributes.data_product = \"rework-history\"" && google_pubsub_subscription.subscriptions["test-events-pull"].ack_deadline_seconds == 120
    error_message = "filter and ack_deadline_seconds must reach the subscription."
  }

  assert {
    condition     = google_pubsub_subscription.subscriptions["test-events-push"].push_config[0].oidc_token[0].audience == "https://custom-audience.example.com/events"
    error_message = "An explicit audience must be used as given."
  }

  assert {
    condition     = google_pubsub_subscription.subscriptions["test-events-push-root"].push_config[0].oidc_token[0].audience == "https://trigger-123456789.europe-west3.run.app"
    error_message = "An endpoint without a path must be its own audience."
  }

  assert {
    condition     = google_pubsub_subscription.subscriptions["test-events-push-query"].push_config[0].oidc_token[0].audience == "https://trigger-123456789.europe-west3.run.app"
    error_message = "The default audience must drop the query string."
  }

  assert {
    condition     = google_pubsub_topic.topic.message_storage_policy[0].allowed_persistence_regions == toset(["europe-west3"])
    error_message = "message_storage_regions must reach the topic."
  }
}

run "publishers_are_granted_on_the_topic" {
  command = plan

  variables {
    publishers = ["serviceAccount:publisher@other-project.iam.gserviceaccount.com"]
  }

  assert {
    condition     = google_pubsub_topic_iam_member.publishers["serviceAccount:publisher@other-project.iam.gserviceaccount.com"].role == "roles/pubsub.publisher"
    error_message = "Publishers must get roles/pubsub.publisher on the topic."
  }
}

run "schema_is_attached_to_the_topic" {
  command = apply

  variables {
    schema = {
      type       = "AVRO"
      definition = "{\"type\":\"record\",\"name\":\"Event\",\"fields\":[{\"name\":\"data_product\",\"type\":\"string\"}]}"
    }
  }

  assert {
    condition     = google_pubsub_schema.schema[0].name == "test-events-schema"
    error_message = "The schema must be named <topic_name>-schema."
  }

  assert {
    condition     = google_pubsub_topic.topic.schema_settings[0].schema == google_pubsub_schema.schema[0].id && google_pubsub_topic.topic.schema_settings[0].encoding == "JSON"
    error_message = "The topic must use the schema, with JSON encoding by default."
  }
}

run "dead_letter_wires_topic_subscription_and_iam" {
  command = apply

  variables {
    dead_letter_max_delivery_attempts = 10
    subscriptions = {
      "test-events-to-trigger" = {
        push_endpoint              = "https://trigger-123456789.europe-west3.run.app/events"
        oidc_service_account_email = "invoker@test-project.iam.gserviceaccount.com"
      }
    }
  }

  assert {
    condition     = google_pubsub_topic.dead_letter[0].name == "test-events-dead-letter" && google_pubsub_subscription.dead_letter[0].name == "test-events-dead-letter"
    error_message = "The dead-letter topic and subscription must be named <topic_name>-dead-letter."
  }

  assert {
    condition     = google_pubsub_subscription.subscriptions["test-events-to-trigger"].dead_letter_policy[0].dead_letter_topic == google_pubsub_topic.dead_letter[0].id && google_pubsub_subscription.subscriptions["test-events-to-trigger"].dead_letter_policy[0].max_delivery_attempts == 10
    error_message = "Every subscription must send failed messages to the dead-letter topic."
  }

  assert {
    condition     = google_pubsub_topic_iam_member.dead_letter_publisher[0].member == "serviceAccount:service-123456789@gcp-sa-pubsub.iam.gserviceaccount.com"
    error_message = "The Pub/Sub service agent must be able to publish to the dead-letter topic."
  }

  assert {
    condition     = google_pubsub_subscription_iam_member.dead_letter_subscriber["test-events-to-trigger"].role == "roles/pubsub.subscriber"
    error_message = "The Pub/Sub service agent must be a subscriber on every subscription that dead-letters."
  }
}

run "push_without_oidc_is_rejected" {
  command = plan

  variables {
    subscriptions = {
      "test-events-to-trigger" = {
        push_endpoint = "https://trigger-123456789.europe-west3.run.app/events"
      }
    }
  }

  expect_failures = [var.subscriptions]
}

run "plain_http_push_is_rejected" {
  command = plan

  variables {
    subscriptions = {
      "test-events-to-trigger" = {
        push_endpoint              = "http://trigger.example.com/events"
        oidc_service_account_email = "invoker@test-project.iam.gserviceaccount.com"
      }
    }
  }

  expect_failures = [var.subscriptions]
}

run "dead_letter_attempts_out_of_range_are_rejected" {
  command = plan

  variables {
    dead_letter_max_delivery_attempts = 3
  }

  expect_failures = [var.dead_letter_max_delivery_attempts]
}

run "goog_topic_name_is_rejected" {
  command = plan

  variables {
    topic_name = "google-events"
  }

  expect_failures = [var.topic_name]
}

run "bare_email_publisher_is_rejected" {
  command = plan

  variables {
    publishers = ["publisher@other-project.iam.gserviceaccount.com"]
  }

  expect_failures = [var.publishers]
}

run "dead_letter_name_is_reserved" {
  command = plan

  variables {
    dead_letter_max_delivery_attempts = 10
    subscriptions = {
      "test-events-dead-letter" = {}
    }
  }

  expect_failures = [google_pubsub_subscription.dead_letter]
}

run "dead_letter_name_is_free_without_dead_lettering" {
  command = plan

  variables {
    subscriptions = {
      "test-events-dead-letter" = {}
    }
  }

  assert {
    condition     = length(google_pubsub_subscription.dead_letter) == 0 && google_pubsub_subscription.subscriptions["test-events-dead-letter"].name == "test-events-dead-letter"
    error_message = "Without dead-lettering, <topic_name>-dead-letter is an ordinary subscription name."
  }
}
