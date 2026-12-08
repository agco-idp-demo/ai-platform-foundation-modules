# Contract tests for the bigquery module.
#
# mock_provider is required: the Validate workflow has no GCP credentials, so a real provider
# would fail to configure.

mock_provider "google" {}

variables {
  project_id = "test-project"
  dataset_id = "test_dataset"
  labels     = { environment = "test" }
}

run "defaults" {
  command = plan

  assert {
    condition     = upper(google_bigquery_dataset.dataset.location) == "EUROPE-WEST3"
    error_message = "The default location must be europe-west3."
  }

  assert {
    condition     = google_bigquery_dataset.dataset.delete_contents_on_destroy == false
    error_message = "delete_contents_on_destroy must be off by default."
  }

  assert {
    condition     = google_bigquery_dataset.dataset.labels == tomap({ environment = "test" })
    error_message = "The dataset must carry the module's labels."
  }

  assert {
    condition     = length(google_bigquery_dataset.dataset.access) == 1
    error_message = "Only the default projectOwners entry is expected."
  }

  assert {
    condition     = length(google_bigquery_table.table) == 0
    error_message = "No tables without var.tables."
  }
}

run "tables_get_labels_and_protection" {
  command = plan

  variables {
    tables = [
      {
        table_id = "orders"
        schema   = "[{\"name\":\"id\",\"type\":\"STRING\",\"mode\":\"REQUIRED\"}]"
        labels   = { data = "orders", environment = "override" }
      },
      {
        table_id            = "scratch"
        schema              = "[{\"name\":\"id\",\"type\":\"STRING\"}]"
        deletion_protection = false
      },
    ]
  }

  assert {
    condition     = google_bigquery_table.table["orders"].labels == tomap({ data = "orders", environment = "override" })
    error_message = "A table's own labels must be merged over the module's labels."
  }

  assert {
    condition     = google_bigquery_table.table["scratch"].labels == tomap({ environment = "test" })
    error_message = "A table without labels must get the module's labels."
  }

  assert {
    condition     = google_bigquery_table.table["orders"].deletion_protection == true
    error_message = "Tables must be protected from deletion by default."
  }

  assert {
    condition     = google_bigquery_table.table["scratch"].deletion_protection == false
    error_message = "A table's own deletion_protection must win."
  }
}

run "views_get_labels" {
  command = plan

  variables {
    views = [{ view_id = "recent", query = "SELECT 1" }]
  }

  assert {
    condition     = google_bigquery_table.view["recent"].labels == tomap({ environment = "test" })
    error_message = "Views must get the module's labels."
  }

  assert {
    condition     = google_bigquery_table.view["recent"].view[0].use_legacy_sql == false
    error_message = "Views must use standard SQL by default."
  }
}

run "access_entries" {
  command = plan

  variables {
    access = [
      { role = "roles/bigquery.dataOwner", special_group = "projectOwners" },
      { role = "roles/bigquery.dataViewer", group_by_email = "readers@example.com" },
    ]
  }

  assert {
    condition     = length(google_bigquery_dataset.dataset.access) == 2
    error_message = "Both access entries must be set."
  }
}

run "rejects_public_access" {
  command = plan

  variables {
    access = [{ role = "READER", special_group = "allAuthenticatedUsers" }]
  }

  expect_failures = [var.access]
}

run "rejects_entry_without_one_entity" {
  command = plan

  variables {
    access = [{ role = "READER", user_by_email = "a@example.com", group_by_email = "b@example.com" }]
  }

  expect_failures = [var.access]
}

run "rejects_unknown_role" {
  command = plan

  variables {
    access = [{ role = "roles/bigquery.admin", special_group = "projectOwners" }]
  }

  expect_failures = [var.access]
}

run "rejects_invalid_dataset_id" {
  command = plan

  variables {
    dataset_id = "sample-test-app"
  }

  expect_failures = [var.dataset_id]
}

run "rejects_empty_labels" {
  command = plan

  variables {
    labels = {}
  }

  expect_failures = [var.labels]
}

run "rejects_bad_time_travel" {
  command = plan

  variables {
    max_time_travel_hours = 30
  }

  expect_failures = [var.max_time_travel_hours]
}

run "rejects_duplicate_tables" {
  command = plan

  variables {
    tables = [
      { table_id = "a", schema = "[]" },
      { table_id = "a", schema = "[]" },
    ]
  }

  expect_failures = [var.tables]
}

run "access_roles_are_primitive" {
  command = plan

  variables {
    access = [
      { role = "roles/bigquery.dataOwner", special_group = "projectOwners" },
      { role = "roles/bigquery.dataViewer", group_by_email = "readers@example.com" },
    ]
  }

  assert {
    condition     = toset([for entry in google_bigquery_dataset.dataset.access : entry.role]) == toset(["OWNER", "READER"])
    error_message = "IAM data roles must be written as primitive roles to avoid a permanent diff."
  }
}

run "materialized_views_and_routines" {
  command = plan

  variables {
    materialized_views = [{ view_id = "daily", query = "SELECT 1 AS x" }]
    routines = [{
      routine_id      = "add_one"
      routine_type    = "SCALAR_FUNCTION"
      language        = "SQL"
      definition_body = "x + 1"
      return_type     = "{\"typeKind\":\"INT64\"}"
      description     = "Adds one."
      arguments       = [{ name = "x", data_type = "{\"typeKind\":\"INT64\"}", argument_kind = "FIXED_TYPE", mode = "IN" }]
    }]
  }

  assert {
    condition     = google_bigquery_table.materialized_view["daily"].labels == tomap({ environment = "test" })
    error_message = "Materialized views must get the module's labels."
  }

  assert {
    condition     = google_bigquery_routine.routine["add_one"].routine_type == "SCALAR_FUNCTION"
    error_message = "The routine must be planned."
  }
}
