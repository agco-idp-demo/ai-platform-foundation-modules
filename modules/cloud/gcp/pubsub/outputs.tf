# IDs of the topic, subscriptions, schema and dead-letter resources this module creates.

output "topic_id" {
  description = "The topic ID, `projects/<project>/topics/<name>`."
  value       = google_pubsub_topic.topic.id
}

output "topic_name" {
  description = "The topic name."
  value       = google_pubsub_topic.topic.name
}

output "subscription_ids" {
  description = "The subscription IDs, keyed by subscription name."
  value       = { for name, s in google_pubsub_subscription.subscriptions : name => s.id }
}

output "schema_id" {
  description = "The schema ID, or null when no schema is set."
  value       = try(google_pubsub_schema.schema[0].id, null)
}

output "dead_letter_topic_id" {
  description = "The dead-letter topic ID, or null when dead-lettering is off."
  value       = try(google_pubsub_topic.dead_letter[0].id, null)
}

output "dead_letter_subscription_id" {
  description = "The pull subscription on the dead-letter topic, or null when dead-lettering is off."
  value       = try(google_pubsub_subscription.dead_letter[0].id, null)
}
