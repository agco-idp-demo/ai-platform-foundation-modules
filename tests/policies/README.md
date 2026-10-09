# Policy Checks

Policy scanning is executed via `scripts/policy.sh`.

- Checkov configuration: `.checkov.yaml`
- TFLint configuration: `.tflint.hcl`

## In CI

| Scanner | Blocks the merge | Where results go |
|---|---|---|
| tflint | Yes, through `ci-success` | Job log, inline PR annotations |
| trivy | Yes (HIGH and CRITICAL), through `ci-success` | Security tab |
| checkov | No (`soft-fail: true`) | Job summary, one PR comment updated on every push, Security tab |

The checkov report (`scripts/checkov-report.sh`) lists findings in files the pull request changes
first. Findings already present in other files are folded under a separate count, so a pull request
only has to look at what it touched.
