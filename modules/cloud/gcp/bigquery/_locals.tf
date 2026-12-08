locals {
  # The API stores IAM data roles as primitive roles; writing the primitive role avoids a
  # permanent diff.
  access_roles = {
    "roles/bigquery.dataOwner"  = "OWNER"
    "roles/bigquery.dataEditor" = "WRITER"
    "roles/bigquery.dataViewer" = "READER"
    "OWNER"                     = "OWNER"
    "WRITER"                    = "WRITER"
    "READER"                    = "READER"
  }

  # The module's labels on every table and view; a table's own labels win on a clash.
  tables             = { for table in var.tables : table.table_id => merge(table, { labels = merge(var.labels, table.labels) }) }
  views              = { for view in var.views : view.view_id => merge(view, { labels = merge(var.labels, view.labels) }) }
  materialized_views = { for view in var.materialized_views : view.view_id => merge(view, { labels = merge(var.labels, view.labels) }) }
  external_tables    = { for table in var.external_tables : table.table_id => merge(table, { labels = merge(var.labels, table.labels) }) }
  routines           = { for routine in var.routines : routine.routine_id => routine }
}
