#!/usr/bin/env sh
set -eu

RESULTS=${1:-}
CHANGED_FILES=${2:-}
if [ -z "$RESULTS" ]; then
  echo "usage: ./scripts/checkov-report.sh <checkov.json> [changed-files.txt]"
  exit 1
fi

findings=$(jq -c '
  [if type == "array" then .[] else . end
   | .results.failed_checks[]?
   | {
       id: .check_id,
       name: .check_name,
       guideline: (.guideline // ""),
       file: (.repo_file_path // .file_path | ltrimstr("/")),
       lines: "\(.file_line_range[0])-\(.file_line_range[1])",
       resource: .resource
     }]
  | unique_by([.file, .resource, .id])
' "$RESULTS")
passed=$(jq '[if type == "array" then .[] else . end | .summary.passed // 0] | add // 0' "$RESULTS")

if [ -n "$CHANGED_FILES" ] && [ -f "$CHANGED_FILES" ]; then
  pr_mode=true
  changed=$(jq -R . "$CHANGED_FILES" | jq -cs .)
else
  pr_mode=false
  changed='[]'
fi

in_pr=$(echo "$findings" | jq -c --argjson changed "$changed" '[.[] | select(.file as $f | $changed | index($f))]')
elsewhere=$(echo "$findings" | jq -c --argjson changed "$changed" '[.[] | select(.file as $f | $changed | index($f) | not)]')
total=$(echo "$findings" | jq length)
in_pr_count=$(echo "$in_pr" | jq length)
elsewhere_count=$(echo "$elsewhere" | jq length)

table() {
  echo "| Check | What it checks | Resource | File |"
  echo "|---|---|---|---|"
  echo "$1" | jq -r '.[] | "| \(if .guideline == "" then "`\(.id)`" else "[`\(.id)`](\(.guideline))" end) | \(.name | gsub("\\|"; "\\\\|")) | `\(.resource)` | `\(.file):\(.lines)` |"'
}

echo "<!-- checkov-report -->"
echo "### Checkov report"
echo ""
echo "Passed: **$passed**. Failed: **$total**. Checkov reports findings and does not block the merge."
echo ""

if [ "$pr_mode" = true ]; then
  echo "#### Findings in files this pull request changes: $in_pr_count"
  echo ""
  if [ "$in_pr_count" -eq 0 ]; then
    echo "None."
  else
    table "$in_pr"
  fi
  echo ""
  if [ "$elsewhere_count" -gt 0 ]; then
    echo "<details><summary>Findings already in files this pull request does not change: $elsewhere_count</summary>"
    echo ""
    table "$elsewhere"
    echo ""
    echo "</details>"
  fi
else
  if [ "$total" -eq 0 ]; then
    echo "No findings."
  else
    table "$findings"
  fi
fi
