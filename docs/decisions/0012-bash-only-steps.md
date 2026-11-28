# 0012. Support bash steps only; never support ADO tasks

- **Date:** 2026-11-27
- **Area:** pipeline
- **Deciders:** Repository owner
- **Supersedes:** none

## Context

Fully built pipelines contain `task:` steps. On a real agent, tasks are downloaded from the ADO organization. Shims for common tasks were considered.

## Decision

Pipelines run **bash steps only**: `bash:` and `script:` (which runs with bash). `checkout: self` and `checkout: none` are accepted. Everything else is rejected before anything runs, including every `task:` (even `Bash@3` and `CmdLine@2`), `publish:`, `download:`, `pwsh:` and `powershell:`. There is no flag to skip rejected steps. ADO tasks will not be supported.

## Consequences

- The runner stays small and predictable.
- Pipelines tested locally must be written with bash steps.
- Validation lists every rejected step at once, so users can fix them in one pass.

## Alternatives considered

- **Built-in and user-defined task shims.** Rejected: shims only approximate real tasks, and they grow without limit.
- **Skipping tasks with a warning.** Rejected: a local pass that skipped steps proves nothing.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-11-27: Accepted
