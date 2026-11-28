# 0010. Name the project ci-sandbox

- **Date:** 2026-11-27
- **Area:** scope
- **Deciders:** Repository owner
- **Supersedes:** none

## Context

The project started as `ado-sandbox`. The sandbox and network design aren't specific to Azure DevOps, even though ADO pipelines are the first supported format.

## Decision

Name the project **ci-sandbox**. Images are `ci-sandbox` and `ci-sandbox-proxy`. ADO-specific parts keep ADO names (for example `ado-env.sh`).

## Consequences

- Leaves room for other CI formats later, without a rename. Whether to support them is an open question.
- The local folder may still be named `ado-sandbox` until it is renamed.

## Alternatives considered

- **Keep `ado-sandbox`.** Rejected: ties the name to one CI system.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-11-27: Accepted
