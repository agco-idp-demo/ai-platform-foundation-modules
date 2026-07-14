#!/usr/bin/env sh
set -eu

ACTION=${1:-}
if [ -z "$ACTION" ]; then
  echo "usage: ./scripts/iac.sh <validate|test>"
  exit 1
fi

run_validate() {
  find modules -mindepth 2 -maxdepth 4 -type f -name "main.tf" | while read -r file; do
    dir=$(dirname "$file")
    echo "==> validating $dir"
    terraform -chdir="$dir" init -backend=false -input=false >/dev/null
    terraform -chdir="$dir" validate
  done
}

run_test() {
  find modules -mindepth 2 -maxdepth 4 -type d -name tests | while read -r test_dir; do
    module_dir=$(dirname "$test_dir")
    echo "==> testing $module_dir"
    terraform -chdir="$module_dir" init -backend=false -input=false >/dev/null
    terraform -chdir="$module_dir" test
  done
}

case "$ACTION" in
  validate)
    run_validate
    ;;
  test)
    run_test
    ;;
  *)
    echo "unknown action: $ACTION"
    exit 1
    ;;
esac
