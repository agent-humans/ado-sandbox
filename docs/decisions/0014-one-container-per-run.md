# 0014. Run all jobs of a pipeline in one container

- **Date:** 2026-11-27
- **Area:** pipeline
- **Deciders:** Repository owner
- **Supersedes:** none

## Context

Hosted agents give every job a fresh machine. Giving every job a fresh container would need an orchestrator on the host, and a way to pass output variables and workspace changes between containers. The sandbox must never get the Docker socket.

## Decision

Run all jobs of a pipeline in one sandbox container, one after another. Reset the per-job folders (`/__w/1/a`, `/__w/1/b`, `/__w/_temp`) between jobs. The workspace `/__w/1/s` is shared for the whole run.

## Consequences

- The runner stays inside the sandbox, with no host-side orchestrator.
- Software installed with `sudo` in one job stays for later jobs, which a hosted agent wouldn't do. A pipeline can pass locally and fail in CI because of this.

## Alternatives considered

- **A fresh container per job.** More faithful, but needs a host-side orchestrator. Still under discussion: see the open questions in `docs/architecture.md`.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-11-27: Proposed
- 2026-11-28: Rejected (each job gets a fresh container instead: [0038](0038-fresh-container-per-job.md))
