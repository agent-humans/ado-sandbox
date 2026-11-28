# 0002. Use a Docker container as the sandbox

- **Date:** 2026-11-27
- **Area:** platform
- **Deciders:** Repository owner
- **Supersedes:** none

## Context

The sandbox must isolate pipeline steps from the host and control their network access. It must run on a Windows developer machine as well as on Linux and macOS.

## Decision

The sandbox is a Docker container, built from the `Dockerfile` in this repository. No other isolation layers (VMs, nested containers) and no second container runtime.

## Consequences

- Fast to start, and available on Windows through Docker Desktop.
- Close to how container jobs run in CI.
- Isolation is only as strong as the container runtime. Container escapes are out of scope (see `docs/architecture.md` §7).

## Alternatives considered

- **A virtual machine.** Stronger isolation, but slower, heavier, and harder to script on every host OS.
- **Running directly on the host.** No isolation and no network control.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-11-27: Accepted
