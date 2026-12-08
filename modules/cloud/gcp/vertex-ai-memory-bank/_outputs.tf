output "id" {
  description = "Engine ID in the form projects/<project>/locations/<region>/reasoningEngines/<id>."
  value       = google_vertex_ai_reasoning_engine.memory_bank.id
}

output "name" {
  description = "Server-generated engine ID (the last part of id)."
  value       = google_vertex_ai_reasoning_engine.memory_bank.name
}

output "region" {
  description = "Region of the engine."
  value       = google_vertex_ai_reasoning_engine.memory_bank.region
}

output "memory_bank" {
  description = "The engine resource."
  value       = google_vertex_ai_reasoning_engine.memory_bank
}
