locals {
  # A bare model ID (for example gemini-2.5-flash) becomes the full publisher model path in the
  # engine's project and region; a full path is used as given.
  model_prefix     = "projects/${var.project_id}/locations/${var.region}/publishers/google/models/"
  generation_model = var.generation_model == null ? null : (startswith(var.generation_model, "projects/") ? var.generation_model : "${local.model_prefix}${var.generation_model}")
  embedding_model  = var.embedding_model == null ? null : (startswith(var.embedding_model, "projects/") ? var.embedding_model : "${local.model_prefix}${var.embedding_model}")
}
