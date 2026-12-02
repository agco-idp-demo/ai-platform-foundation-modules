# Copyright 2026 Google. This software is provided as-is, without warranty or
# representation for any use or purpose. Your use of it is subject to your
# agreement with Google.

# ML Modeling Golden Path Module (`ml-modeling-gp`)
# This module orchestrates parameterized multi-bucket Cloud Storage (`storage.tf`), shared GKE cluster accessor identities, tenant workload service accounts (`sa.tf`), central MLflow integration (`mlflow.tf`), and optional Voxel 51 / FiftyOne raw-images GCS bucket IAM bridge & MongoDB secret integration (`voxel51.tf`).
