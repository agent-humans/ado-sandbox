# 0049. Reject `container:` jobs and `services:` for now

- **Date:** 2026-11-28
- **Area:** pipeline
- **Deciders:** Repository owner
- **Supersedes:** none

## Context

ADO jobs can run inside a given container image (`container:`) and start service containers (`services:`). Open question 11 in `docs/architecture.md` asked whether to run them behind the same proxy, with service containers on `sandbox-internal`.

## Decision

Validation rejects any job with `container:` or `services:`, and any pipeline-level `resources.containers` that a job uses, with a message naming the key, before anything runs. This can be revisited once the host-side orchestrator ([0039](0039-host-side-orchestrator.md)) exists, since it would be the one to start those containers.

## Consequences

- Pipelines that rely on container jobs or service containers can't run locally yet.
- No extra images, users or networks to secure for now.

## Alternatives considered

- **Support them now:** run the job's image with a `vsts` user and sudo added, behind the same proxy, and put service containers on `sandbox-internal`. Deferred until it's needed.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-11-28: Accepted
