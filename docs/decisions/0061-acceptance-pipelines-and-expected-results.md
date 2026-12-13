# 0061. Acceptance pipelines: where expected results come from, and a synthetic Azure pipeline

- **Date:** 2026-12-13
- **Area:** testing
- **Deciders:** Repository owner
- **Supersedes:** none

## Context

The fixtures spec asked which real pipelines to use (progress.md "Awaiting" item 6) and whether expected results are recorded from ADO or written by hand; pipeline-mode asked the same about results fidelity. Real pipelines aren't available yet, which blocked the fixtures spec. The owner answered on 2026-12-13.

## Decision

1. **Expected results for real pipelines are recorded from a real ADO run** of the same pipeline.
2. **Expected results for synthetic fixtures are written by hand,** when the fixture can't run in ADO the same way: `synthetic-task`, `synthetic-unexpanded`, `synthetic-blocked` and similar.
3. **A synthetic pipeline that signs in to Azure with bash only,** `examples/pipelines/synthetic-azure-bash.full.yml`, counts as one of the acceptance pipelines. It has two jobs, Dev then Prod, each with its own service principal from a variable group (`azure-sp-dev`, `azure-sp-prod`), with variables prefixed `DEV_` and `PROD_` so one flat `--var-file` holds both, and the secret passed to the step through `env:`. Each job checks out `self` and runs two scripts: `examples/pipelines/scripts/azure-signin.sh` and `examples/pipelines/scripts/azure-list-groups.sh`. Running it needs the sign-in hosts on the allowlist, an image built with `INSTALL_AZCLI=true`, and real values; its end-to-end test is skipped with `require_connection` when no test connection is configured.
4. **Real pipelines are added as the owner supplies them.** They don't block the fixtures spec.

## Consequences

- Real pipelines are checked against what ADO actually did, not against a reading of the YAML.
- The fixtures spec can be built now, with the synthetic Azure pipeline in place of the first real one.
- The Azure pipeline's end-to-end run is only verified on a machine with a test service principal configured.

## Alternatives considered

- **Write every expected result by hand.** Not chosen for real pipelines: it checks the reader's understanding of ADO, not ADO.
- **Wait for real pipelines.** Not chosen: it blocked the fixtures spec and everything that depends on it.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-12-13: Accepted
