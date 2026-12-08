variable "project_id" {
  description = "Project the engine is created in."
  type        = string
}

variable "region" {
  description = "Vertex AI region of the engine, for example europe-west4. ForceNew."
  type        = string
}

variable "display_name" {
  description = "Display name of the engine."
  type        = string

  validation {
    condition     = length(trimspace(var.display_name)) > 0
    error_message = "display_name must not be empty."
  }
}

variable "description" {
  description = "Engine description."
  type        = string
  default     = null
}

variable "labels" {
  description = "Engine labels."
  type        = map(string)

  validation {
    condition     = length(var.labels) > 0
    error_message = "labels must not be empty."
  }
}

variable "deletion_policy" {
  description = <<-EOT
    What Terraform does when the engine would be destroyed: PREVENT (fail, default), DELETE
    (delete; fails while memories exist), FORCE (delete with its memories) or ABANDON (only
    drop it from state).
  EOT
  type        = string
  default     = "PREVENT"

  validation {
    condition     = contains(["PREVENT", "DELETE", "FORCE", "ABANDON"], var.deletion_policy)
    error_message = "deletion_policy must be PREVENT, DELETE, FORCE or ABANDON."
  }
}

variable "kms_key_name" {
  description = "Cloud KMS key for the engine (CMEK), in the engine's region. Null: Google-managed encryption. ForceNew."
  type        = string
  default     = null
}

variable "generation_model" {
  description = "Model that extracts memories: a model ID (gemini-2.5-flash) or a full publisher model path. Null: the service default."
  type        = string
  default     = null
}

variable "embedding_model" {
  description = "Model that embeds memories for similarity search: a model ID (text-embedding-005) or a full publisher model path. Null: the service default."
  type        = string
  default     = null
}

variable "disable_memory_revisions" {
  description = "Do not keep revisions of memories. Null: the service default (revisions kept)."
  type        = bool
  default     = null
}

variable "ttl" {
  description = "Memory lifetimes as durations in seconds (\"2592000s\"). Null: memories do not expire."
  type = object({
    default_ttl                 = optional(string)
    memory_revision_default_ttl = optional(string)
    granular = optional(object({
      create_ttl           = optional(string)
      generate_created_ttl = optional(string)
      generate_updated_ttl = optional(string)
    }))
  })
  default = null

  validation {
    condition = var.ttl == null ? true : alltrue([
      for value in [
        var.ttl.default_ttl,
        var.ttl.memory_revision_default_ttl,
        try(var.ttl.granular.create_ttl, null),
        try(var.ttl.granular.generate_created_ttl, null),
        try(var.ttl.granular.generate_updated_ttl, null),
      ] : value == null ? true : can(regex("^[0-9]+(\\.[0-9]+)?s$", value))
    ])
    error_message = "TTL values must be durations in seconds, for example \"86400s\"."
  }
}

variable "customization_configs" {
  description = <<-EOT
    What memories are extracted, per set of scope keys. managed_topics take Google's topics
    (USER_PERSONAL_INFO, USER_PREFERENCES, KEY_CONVERSATION_DETAILS, EXPLICIT_INSTRUCTIONS);
    custom_topics add own topics with a label and a description. Empty: the service default.
  EOT
  type = list(object({
    scope_keys                        = optional(list(string))
    enable_third_person_memories      = optional(bool)
    disable_natural_language_memories = optional(bool)
    managed_topics                    = optional(list(string), [])
    custom_topics = optional(list(object({
      label       = string
      description = string
    })), [])
  }))
  default = []

  validation {
    condition = alltrue(flatten([
      for config in var.customization_configs : [
        for topic in config.managed_topics :
        contains(["USER_PERSONAL_INFO", "USER_PREFERENCES", "KEY_CONVERSATION_DETAILS", "EXPLICIT_INSTRUCTIONS"], topic)
      ]
    ]))
    error_message = "managed_topics must be USER_PERSONAL_INFO, USER_PREFERENCES, KEY_CONVERSATION_DETAILS or EXPLICIT_INSTRUCTIONS."
  }
}
