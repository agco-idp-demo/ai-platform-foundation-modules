#!/usr/bin/env sh
set -eu

if command -v tflint >/dev/null 2>&1; then
  tflint --recursive
else
  echo "tflint not found; skipping tflint"
fi

if command -v tfsec >/dev/null 2>&1; then
  tfsec .
else
  echo "tfsec not found; skipping tfsec"
fi

if command -v checkov >/dev/null 2>&1; then
  checkov -d . --config-file .checkov.yaml
else
  echo "checkov not found; skipping checkov"
fi
