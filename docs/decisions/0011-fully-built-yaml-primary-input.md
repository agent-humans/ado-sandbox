# 0011. Run fully built ADO YAML as the primary input

- **Date:** 2026-11-27
- **Area:** pipeline
- **Deciders:** Repository owner
- **Supersedes:** none

## Context

Real ADO pipelines use templates, `extends`, parameters and `${{ }}` expressions. ADO expands all of these before it runs a pipeline, and it can export the result ("Download full YAML", or the preview-run API's `finalYaml`).

## Decision

The primary goal of ci-sandbox is to run a **fully built** pipeline end to end: `run-sandbox pipeline <file>`. ci-sandbox does not expand templates or evaluate `${{ }}`. Input that still contains `template:`, `extends:` or `${{` is rejected. Single scripts and bare step lists remain as secondary modes, run as a one-job pipeline.

## Consequences

- ci-sandbox runs what ADO would run, without reimplementing ADO's template engine.
- The runner must support stages, jobs, `dependsOn`, conditions, matrix and output variables.
- Users need an extra step to get the full YAML. A helper for that is an open question.

## Alternatives considered

- **Expanding raw pipeline YAML ourselves.** Rejected: large, and it would never match ADO exactly.
- **Steps only.** Rejected: doesn't test real pipelines end to end.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-11-27: Accepted
