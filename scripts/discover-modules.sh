#!/usr/bin/env sh
set -eu

EVENT_NAME=${EVENT_NAME:-}
BASE_SHA=${BASE_SHA:-}
HEAD_SHA=${HEAD_SHA:-}

all_modules=$(find modules -mindepth 2 -maxdepth 4 -type f -name main.tf -exec dirname {} \; | sort)
all_test_modules=$(find modules -mindepth 2 -maxdepth 4 -type d -name tests -exec dirname {} \; | sort)

scope="full"
reason="event is $EVENT_NAME"
modules="$all_modules"
test_modules="$all_test_modules"

if [ "$EVENT_NAME" = "pull_request" ]; then
  changed_files=$(git diff --name-only "$BASE_SHA" "$HEAD_SHA")
  # shared tooling can affect every module, so keep a full run; other files outside modules/ (docs, templates) are ignored
  global_changes=$(echo "$changed_files" | grep -E '^(scripts/|tests/|Makefile$|\.tflint\.hcl$|\.checkov\.yaml$|trivy\.yaml$|\.github/workflows/ci\.yml$)' || true)

  if [ -z "$global_changes" ]; then
    scope="scoped"
    reason="pull_request diff does not touch shared tooling"
    modules=$(echo "$all_modules" | while read -r m; do
      if [ -n "$m" ] && echo "$changed_files" | grep -q "^$m/"; then echo "$m"; fi
    done)
    test_modules=$(echo "$all_test_modules" | while read -r m; do
      if [ -n "$m" ] && echo "$changed_files" | grep -q "^$m/"; then echo "$m"; fi
    done)
  else
    reason="pull_request diff touches shared tooling (scripts, tests, Makefile, lint/policy config, ci.yml)"
  fi
fi

modules_json=$(echo "$modules" | sed '/^$/d' | jq -R . | jq -cs .)
test_modules_json=$(echo "$test_modules" | sed '/^$/d' | jq -R . | jq -cs .)

if [ -n "${GITHUB_OUTPUT:-}" ]; then
  echo "modules=$modules_json" >> "$GITHUB_OUTPUT"
  echo "test_modules=$test_modules_json" >> "$GITHUB_OUTPUT"
fi

if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
  {
    echo "### Discovered modules ($scope run: $reason)"
    echo "- validate: \`$modules_json\`"
    echo "- test: \`$test_modules_json\`"
  } >> "$GITHUB_STEP_SUMMARY"
fi
