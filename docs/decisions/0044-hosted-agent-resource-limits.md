# 0044. Limit each job's container to a hosted agent's size by default

- **Date:** 2026-11-28
- **Area:** sandbox
- **Deciders:** Repository owner
- **Supersedes:** none

## Context

Open question 5 in `docs/architecture.md`: should CPU and memory default to something close to a Microsoft-hosted Linux agent? Without limits, a pipeline can pass on a large developer machine and fail in CI.

## Decision

- Each sandbox container (one per job, [0038](0038-fresh-container-per-job.md)) is limited by default to **2 CPUs and 7 GB of memory**, like a Microsoft-hosted Linux agent.
- `run-sandbox --cpus <n>` and `--memory <size>` override the defaults for a run.
- The proxy is not limited. Disk use is not limited.

## Consequences

- Builds that only pass on a large machine fail locally.
- Runs can be slower than the machine allows. Users can raise the limits.
- On Docker Desktop, the VM itself must have at least this much. The wrapper should say so clearly when Docker refuses the limits.

## Alternatives considered

- **No default limits.** Faster on big machines, but less faithful to hosted agents.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-11-28: Accepted
