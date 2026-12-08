output "project" {
  description = "Project of the dataset."
  value       = google_bigquery_dataset.dataset.project
}

output "dataset_id" {
  description = "Dataset ID."
  value       = google_bigquery_dataset.dataset.dataset_id
}

output "dataset" {
  description = "The dataset resource."
  value       = google_bigquery_dataset.dataset
}

output "table_ids" {
  description = "Table IDs."
  value       = [for table in google_bigquery_table.table : table.table_id]
}

output "table_fqns" {
  description = "Table IDs in the form projects/<project>/datasets/<dataset>/tables/<table>."
  value       = [for table in google_bigquery_table.table : table.id]
}

output "view_ids" {
  description = "View IDs."
  value       = [for view in google_bigquery_table.view : view.table_id]
}

output "materialized_view_ids" {
  description = "Materialized view IDs."
  value       = [for view in google_bigquery_table.materialized_view : view.table_id]
}

output "external_table_ids" {
  description = "External table IDs."
  value       = [for table in google_bigquery_table.external_table : table.table_id]
}

output "routine_ids" {
  description = "Routine IDs."
  value       = [for routine in google_bigquery_routine.routine : routine.routine_id]
}
