# 0045. Build for ADO only; no pluggable parser until a second format is needed

- **Date:** 2026-11-28
- **Area:** scope
- **Deciders:** Repository owner
- **Supersedes:** none

## Context

The project is named ci-sandbox ([0010](0010-project-name-ci-sandbox.md)) to leave room for other CI formats, such as GitHub Actions. Open question 6 in `docs/architecture.md` asked whether the runner should have a pluggable parser now.

## Decision

The runner reads Azure DevOps YAML only. There is no parser interface or plugin mechanism. Code keeps loading and validating input apart from running jobs where that costs nothing, but no abstraction is added for a format that doesn't exist yet. Supporting a second format needs a new decision record.

## Consequences

- Less code and no speculative interfaces.
- Adding a second format later means refactoring the runner.

## Alternatives considered

- **A format-neutral plan and parser interface now.** Rejected until a second format is actually needed.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-11-28: Accepted
