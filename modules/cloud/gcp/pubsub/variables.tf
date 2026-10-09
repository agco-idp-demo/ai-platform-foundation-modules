# Inputs for the pubsub module. Usage and defaults are described in README.md.

variable "project_id" {
  description = "The project in which to create the topic and its subscriptions."
  type        = string
}

variable "topic_name" {
  description = "The topic name. The dead-letter topic and subscription, when enabled, are named `<topic_name>-dead-letter`, and the schema `<topic_name>-schema`."
  type        = string

  validation {
    condition     = can(regex("^[a-zA-Z][a-zA-Z0-9._~+%-]{2,239}$", var.topic_name)) && !startswith(lower(var.topic_name), "goog")
    error_message = "topic_name must start with a letter, be 3 to 240 characters of letters, digits and . _ ~ + % -, and must not start with goog."
  }
}

variable "labels" {
  description = "Labels applied to every topic and subscription the module creates."
  type        = map(string)
  default     = {}
}

variable "kms_key_name" {
  description = "The KMS key used for CMEK encryption of the topics. Leave empty to use Google-managed encryption. The Pub/Sub service agent needs `roles/cloudkms.cryptoKeyEncrypterDecrypter` on the key."
  type        = string
  default     = ""
}

variable "message_retention_duration" {
  description = "How long the topics keep messages after publishing, so a subscription can replay them, e.g. `86400s`. Null keeps no messages on the topic."
  type        = string
  default     = null

  validation {
    condition     = var.message_retention_duration == null || can(regex("^[0-9]+s$", var.message_retention_duration))
    error_message = "message_retention_duration must be a number of seconds ending in s, e.g. 86400s."
  }
}

variable "message_storage_regions" {
  description = "Regions where Pub/Sub may store messages, e.g. [\"europe-west3\"]. Empty applies no restriction beyond the organization policy."
  type        = list(string)
  default     = []
}

variable "schema" {
  description = <<-EOT
    Optional message schema. Messages that do not match are refused at publish time.

      schema = {
        type       = "AVRO"
        definition = file("event.avsc")
        encoding   = "JSON"
      }
  EOT
  type = object({
    type       = string
    definition = string
    encoding   = optional(string, "JSON")
  })
  default = null

  validation {
    condition     = var.schema == null || contains(["AVRO", "PROTOCOL_BUFFER"], try(var.schema.type, ""))
    error_message = "schema.type must be AVRO or PROTOCOL_BUFFER."
  }

  validation {
    condition     = var.schema == null || contains(["JSON", "BINARY"], try(var.schema.encoding, ""))
    error_message = "schema.encoding must be JSON or BINARY."
  }
}

variable "publishers" {
  description = "Members granted `roles/pubsub.publisher` on the topic, with their principal type, e.g. `serviceAccount:publisher@my-project.iam.gserviceaccount.com`."
  type        = list(string)
  default     = []

  validation {
    condition     = alltrue([for m in var.publishers : strcontains(m, ":")])
    error_message = "Each publisher must carry its principal type, e.g. serviceAccount:..., user:... or group:..."
  }
}

variable "subscriptions" {
  description = <<-EOT
    Subscriptions on the topic, keyed by subscription name. A subscription with `push_endpoint`
    is a push subscription and must set `oidc_service_account_email`; one without is a pull
    subscription.

      subscriptions = {
        "my-topic-to-trigger" = {
          push_endpoint              = "https://my-service-123456789.europe-west3.run.app/events"
          oidc_service_account_email = "invoker@my-project.iam.gserviceaccount.com"
        }
      }

    - `audience`: the OIDC token audience. Defaults to `push_endpoint` without its path, e.g.
      `https://my-service-123456789.europe-west3.run.app`, which is what Cloud Run checks.
    - `filter`: a Pub/Sub filter on message attributes, e.g. `attributes.data_product = "rework-history"`.
    - `ack_deadline_seconds`: 10 to 600, default 60.
    - `message_retention_duration`: how long unacknowledged messages are kept, default `604800s` (7 days).
    - `minimum_backoff` and `maximum_backoff`: wait between retries, default `10s` and `600s`.
  EOT
  type = map(object({
    push_endpoint              = optional(string)
    oidc_service_account_email = optional(string)
    audience                   = optional(string)
    filter                     = optional(string)
    ack_deadline_seconds       = optional(number, 60)
    message_retention_duration = optional(string, "604800s")
    minimum_backoff            = optional(string, "10s")
    maximum_backoff            = optional(string, "600s")
  }))
  default = {}

  validation {
    condition     = alltrue([for name, _ in var.subscriptions : can(regex("^[a-zA-Z][a-zA-Z0-9._~+%-]{2,254}$", name)) && !startswith(lower(name), "goog")])
    error_message = "Each subscription name must start with a letter, be 3 to 255 characters of letters, digits and . _ ~ + % -, and must not start with goog."
  }

  validation {
    condition     = alltrue([for _, s in var.subscriptions : s.push_endpoint == null || startswith(coalesce(s.push_endpoint, "-"), "https://")])
    error_message = "push_endpoint must be an https:// URL."
  }

  validation {
    condition     = alltrue([for _, s in var.subscriptions : s.push_endpoint == null || s.oidc_service_account_email != null])
    error_message = "A push subscription must set oidc_service_account_email, so the endpoint can check who is calling."
  }

  validation {
    condition     = alltrue([for _, s in var.subscriptions : s.ack_deadline_seconds >= 10 && s.ack_deadline_seconds <= 600])
    error_message = "ack_deadline_seconds must be between 10 and 600."
  }
}

variable "dead_letter_max_delivery_attempts" {
  description = "When set, creates the dead-letter topic and a pull subscription on it, and moves a message there from any subscription after this many failed deliveries. 5 to 100. Null creates no dead-letter topic. While set, no entry in `subscriptions` may be named `<topic_name>-dead-letter`."
  type        = number
  default     = null

  validation {
    condition     = var.dead_letter_max_delivery_attempts == null || try(var.dead_letter_max_delivery_attempts >= 5 && var.dead_letter_max_delivery_attempts <= 100, false)
    error_message = "dead_letter_max_delivery_attempts must be between 5 and 100."
  }
}
