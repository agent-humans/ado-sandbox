# 0052. Give each concurrent run its own numbered Compose project

- **Date:** 2026-11-28
- **Area:** platform
- **Deciders:** Repository owner
- **Supersedes:** none

## Context

Each run starts and stops its own proxy ([0037](0037-proxy-per-run.md)). With one fixed Compose project name, `ci-sandbox`, a second run started while the first is going would share and then tear down the first run's proxy and networks. Open question 1 in `docs/architecture.md` §10 asked whether to refuse the second run or give it its own project.

## Decision

- Each run gets its **own Compose project**. The first free name in the sequence `ci-sandbox`, `ci-sandbox-2`, `ci-sandbox-3`, ... is chosen when the run starts, by checking which of those projects are running.
- A project's proxy, `sandbox-internal` and `egress` networks, and job containers belong to that run only, and are removed when it ends ([0037](0037-proxy-per-run.md)).
- The image names stay `ci-sandbox` and `ci-sandbox-proxy`, shared by all runs.
- The runner prints the project name at the start of the run.

## Consequences

- Runs started at the same time don't interfere: separate proxies, separate networks and separate proxy logs.
- Two runs starting at the same moment can pick the same name. The wrapper must detect that (for example, the project already exists when it creates it) and move on to the next number.
- Each concurrent run uses its own CPU and memory limits ([0044](0044-hosted-agent-resource-limits.md)), so several at once can exceed the machine.
- `AGENTS.md`'s naming convention changes from one fixed project name to this sequence.

## Alternatives considered

- **Refuse a second run** with a clear message. Simpler, but blocks running two pipelines at once.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-11-28: Accepted
