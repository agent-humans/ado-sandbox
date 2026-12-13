# 0038. Run each job in a fresh container

- **Date:** 2026-11-28
- **Area:** pipeline
- **Deciders:** Repository owner
- **Supersedes:** none (rejects the Proposed [0014](0014-one-container-per-run.md))

## Context

Hosted agents give every job a fresh machine. The Proposed [0014](0014-one-container-per-run.md) ran all jobs of a pipeline in one container, which is simpler but lets software installed with `sudo` in one job leak into later jobs, so a pipeline could pass locally and fail in CI. Open question 10 in `docs/architecture.md` asked whether each job should get its own container instead.

## Decision

Every job (including each matrix entry and `parallel` copy) runs in its own new sandbox container, created from the image and removed when the job ends. Nothing a job does inside its container, including software installed with `sudo`, reaches a later job. Jobs still run one at a time, in dependency order. `steps` and `script` modes are one job, so one container.

Jobs pass information to each other only through output variables, as in ADO. The host-side orchestrator ([0039](0039-host-side-orchestrator.md)) carries them between containers. The workspace each job sees is set by [0040](0040-fresh-workspace-copy-per-job.md).

## Consequences

- Closer to hosted agents: a missing install in a later job fails locally, as it would in CI.
- Planning and orchestration move to the host, which now needs Python 3.12+ and pyyaml for every run, not only for tests.
- Each job pays a container start, a workspace copy and its own setup.
- The sandbox containers still never get the Docker socket: the host starts them.

## Alternatives considered

- **All jobs in one container** ([0014](0014-one-container-per-run.md)). Simpler, with no host-side orchestrator, but less faithful. Rejected by the owner.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-11-28: Accepted
