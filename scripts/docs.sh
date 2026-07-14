#!/usr/bin/env sh
set -eu

if ! command -v terraform-docs >/dev/null 2>&1; then
  echo "terraform-docs is required for docs generation"
  exit 1
fi

find modules -mindepth 2 -maxdepth 4 -type f -name "main.tf" | while read -r file; do
  module_dir=$(dirname "$file")
  echo "==> generating docs for $module_dir"
  terraform-docs markdown table "$module_dir" > "$module_dir/README.md"
done
