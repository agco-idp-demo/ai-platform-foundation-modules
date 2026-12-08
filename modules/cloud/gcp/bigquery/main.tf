###############################################
#  AGCO BigQuery dataset
#
#  The dataset, tables, views, materialized views, external tables and routines are plain
#  resources, so the module works on google provider 7 and 8. The resource layout follows
#  Google's terraform-google-bigquery module v10.2.1 (Apache 2.0), which still caps the
#  provider below 8.
#
#  Fixed and not configurable: no public dataset access (allUsers / allAuthenticatedUsers),
#  and the module's labels are added to every table and view. Loading data is not part of
#  this module: that is the application's job.
###############################################

resource "google_bigquery_dataset" "dataset" {
  project                         = var.project_id
  dataset_id                      = var.dataset_id
  friendly_name                   = var.friendly_name
  description                     = var.description
  location                        = var.location
  labels                          = var.labels
  resource_tags                   = var.resource_tags
  delete_contents_on_destroy      = var.delete_contents_on_destroy
  default_table_expiration_ms     = var.default_table_expiration_ms
  default_partition_expiration_ms = var.default_partition_expiration_ms
  max_time_travel_hours           = var.max_time_travel_hours
  storage_billing_model           = var.storage_billing_model

  dynamic "default_encryption_configuration" {
    for_each = var.encryption_key == null ? [] : [var.encryption_key]
    content {
      kms_key_name = default_encryption_configuration.value
    }
  }

  dynamic "access" {
    for_each = var.access
    content {
      role           = local.access_roles[access.value.role]
      domain         = access.value.domain != null ? access.value.domain : ""
      group_by_email = access.value.group_by_email != null ? access.value.group_by_email : ""
      user_by_email  = access.value.user_by_email != null ? access.value.user_by_email : ""
      special_group  = access.value.special_group != null ? access.value.special_group : ""
    }
  }
}

resource "google_bigquery_table" "table" {
  for_each = local.tables

  project                  = var.project_id
  dataset_id               = google_bigquery_dataset.dataset.dataset_id
  table_id                 = each.key
  friendly_name            = coalesce(each.value.table_name, each.key)
  description              = each.value.description
  labels                   = each.value.labels
  schema                   = each.value.schema
  clustering               = each.value.clustering
  expiration_time          = each.value.expiration_time != null ? each.value.expiration_time : 0
  require_partition_filter = each.value.require_partition_filter
  deletion_protection      = coalesce(each.value.deletion_protection, var.deletion_protection)

  dynamic "time_partitioning" {
    for_each = each.value.time_partitioning == null ? [] : [each.value.time_partitioning]
    content {
      type          = time_partitioning.value.type
      field         = time_partitioning.value.field
      expiration_ms = time_partitioning.value.expiration_ms != null ? time_partitioning.value.expiration_ms : 0
    }
  }

  dynamic "range_partitioning" {
    for_each = each.value.range_partitioning == null ? [] : [each.value.range_partitioning]
    content {
      field = range_partitioning.value.field
      range {
        start    = range_partitioning.value.range.start
        end      = range_partitioning.value.range.end
        interval = range_partitioning.value.range.interval
      }
    }
  }

  lifecycle {
    # Set by the dataset's default_encryption_configuration.
    ignore_changes = [encryption_configuration]
  }
}

resource "google_bigquery_table" "view" {
  for_each = local.views

  project             = var.project_id
  dataset_id          = google_bigquery_dataset.dataset.dataset_id
  table_id            = each.key
  friendly_name       = each.key
  description         = each.value.description
  labels              = each.value.labels
  deletion_protection = false

  view {
    query          = each.value.query
    use_legacy_sql = each.value.use_legacy_sql
  }

  lifecycle {
    ignore_changes = [encryption_configuration]
  }
}

resource "google_bigquery_table" "materialized_view" {
  for_each = local.materialized_views

  project             = var.project_id
  dataset_id          = google_bigquery_dataset.dataset.dataset_id
  table_id            = each.key
  friendly_name       = each.key
  description         = each.value.description
  labels              = each.value.labels
  clustering          = each.value.clustering
  expiration_time     = each.value.expiration_time != null ? each.value.expiration_time : 0
  max_staleness       = each.value.max_staleness
  deletion_protection = false

  dynamic "time_partitioning" {
    for_each = each.value.time_partitioning == null ? [] : [each.value.time_partitioning]
    content {
      type                     = time_partitioning.value.type
      field                    = time_partitioning.value.field
      expiration_ms            = time_partitioning.value.expiration_ms != null ? time_partitioning.value.expiration_ms : 0
      require_partition_filter = time_partitioning.value.require_partition_filter
    }
  }

  dynamic "range_partitioning" {
    for_each = each.value.range_partitioning == null ? [] : [each.value.range_partitioning]
    content {
      field = range_partitioning.value.field
      range {
        start    = range_partitioning.value.range.start
        end      = range_partitioning.value.range.end
        interval = range_partitioning.value.range.interval
      }
    }
  }

  materialized_view {
    query               = each.value.query
    enable_refresh      = each.value.enable_refresh
    refresh_interval_ms = each.value.refresh_interval_ms
  }

  lifecycle {
    ignore_changes = [encryption_configuration]
  }
}

resource "google_bigquery_table" "external_table" {
  for_each = local.external_tables

  project             = var.project_id
  dataset_id          = google_bigquery_dataset.dataset.dataset_id
  table_id            = each.key
  friendly_name       = each.key
  description         = each.value.description
  labels              = each.value.labels
  expiration_time     = each.value.expiration_time != null ? each.value.expiration_time : 0
  max_staleness       = each.value.max_staleness
  deletion_protection = coalesce(each.value.deletion_protection, var.deletion_protection)

  external_data_configuration {
    autodetect            = each.value.autodetect
    compression           = each.value.compression
    ignore_unknown_values = each.value.ignore_unknown_values
    max_bad_records       = each.value.max_bad_records
    schema                = each.value.schema
    source_format         = each.value.source_format
    source_uris           = each.value.source_uris

    dynamic "csv_options" {
      for_each = each.value.csv_options == null ? [] : [each.value.csv_options]
      content {
        quote                 = csv_options.value.quote
        allow_jagged_rows     = csv_options.value.allow_jagged_rows
        allow_quoted_newlines = csv_options.value.allow_quoted_newlines
        encoding              = csv_options.value.encoding
        field_delimiter       = csv_options.value.field_delimiter
        skip_leading_rows     = csv_options.value.skip_leading_rows
      }
    }

    dynamic "google_sheets_options" {
      for_each = each.value.google_sheets_options == null ? [] : [each.value.google_sheets_options]
      content {
        range             = google_sheets_options.value.range
        skip_leading_rows = google_sheets_options.value.skip_leading_rows
      }
    }

    dynamic "hive_partitioning_options" {
      for_each = each.value.hive_partitioning_options == null ? [] : [each.value.hive_partitioning_options]
      content {
        mode              = hive_partitioning_options.value.mode
        source_uri_prefix = hive_partitioning_options.value.source_uri_prefix
      }
    }
  }

  lifecycle {
    ignore_changes = [encryption_configuration]
  }
}

resource "google_bigquery_routine" "routine" {
  for_each = local.routines

  project         = var.project_id
  dataset_id      = google_bigquery_dataset.dataset.dataset_id
  routine_id      = each.key
  routine_type    = each.value.routine_type
  language        = each.value.language
  definition_body = each.value.definition_body
  return_type     = each.value.return_type
  description     = each.value.description

  dynamic "arguments" {
    for_each = each.value.arguments
    content {
      name          = arguments.value.name
      data_type     = arguments.value.data_type
      argument_kind = arguments.value.argument_kind
      mode          = arguments.value.mode
    }
  }
}
