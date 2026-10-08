#!/usr/bin/env sh
set -eu

if command -v tflint >/dev/null 2>&1; then
  tflint --recursive
else
  echo "tflint not found; skipping tflint"
fi

if command -v trivy >/dev/null 2>&1; then
  trivy config --exit-code 1 .
else
  echo "trivy not found; skipping trivy"
fi

if command -v checkov >/dev/null 2>&1; then
  checkov -d . --config-file .checkov.yaml
else
  echo "checkov not found; skipping checkov"
fi
