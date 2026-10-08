## What changed

<!-- Summarize the change and why it is needed. -->

### Affected modules

<!-- List module paths, or state that no modules are affected. -->

-

### Behavior and environment impact

- [ ] This change is additive or has no behavior change for existing consumers.
- [ ] I have described any behavior changes, defaults, validation, or migration requirements below.
- [ ] I have confirmed the impact on each relevant environment or explained why an environment is unaffected.

<!-- Include compatibility details, especially for tst/prd or other existing consumers. -->

## Upstream and licensing

- [ ] No upstream module is copied or wrapped.
- [ ] Upstream source and version are documented below, including the reason for reuse or local implementation.
- [ ] Upstream provenance was checked where applicable (for example, `provider_meta.module_name` or a source comparison).
- [ ] Required licence, NOTICE, or reuse-rule changes are included.

<!-- Explain which option applies and link relevant sources or files. -->

## Risks and design decisions

<!-- Call out anything that could fail silently or affect plans, applies, or live workloads. -->

- Delegated provider or data-source behavior and required permissions:
- Defaults, validation, units, or conversion boundaries:
- IAM/resource identity stability and replacement or revocation risks:
- Known plan-time, apply-time, or runtime limitations:

## Verification

- [ ] `make fmt`
- [ ] `make validate`
- [ ] `make test`
- [ ] `make policy`
- [ ] Relevant focused `terraform test` coverage was added or updated.
- [ ] Any check that could not be run, or any untested assumption, is documented below.

<!-- Include notable results, test counts, and known limitations. -->

## Documentation and review checklist

- [ ] Module `README.md` documents every changed input and output.
- [ ] `docs/examples` is updated when a module interface changes.
- [ ] New modules include the required baseline tests and clean policy output.
- [ ] CI passes, or the failing check is explained below.
- [ ] The change is limited to the stated scope and does not include unrelated cleanup.

## Dependencies and merge order

<!-- List downstream repositories, ref-based consumers, or required ordering. State "None" when not applicable. -->

## Reviewer notes

<!-- Add focused review questions, follow-up work, or residual risk. -->
