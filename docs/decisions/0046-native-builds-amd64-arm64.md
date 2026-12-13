# 0046. Build images natively on amd64 and arm64 hosts

- **Date:** 2026-11-28
- **Area:** platform
- **Deciders:** Repository owner
- **Supersedes:** none

## Context

Open question 7 in `docs/architecture.md`: do the images need to support ARM64 hosts, such as Apple Silicon and Windows on ARM? The owner's macOS machine is one. Ubuntu base images exist for both architectures, but optional tools such as pwsh and dotnet have architecture-specific install steps. Hosted agents are amd64.

## Decision

- The images are built locally, for the host's own architecture. Both `Dockerfile` and `proxy/Dockerfile` must build and work on **linux/amd64** and **linux/arm64**.
- Architecture-specific steps use Docker's `TARGETARCH` build argument. An optional tool that has no build for an architecture fails the build with a message naming the tool and the architecture.
- No multi-arch images are published.

## Consequences

- Fast native runs on Apple Silicon and Windows on ARM.
- An arm64 run differs from an amd64 hosted agent. Pipelines that download amd64-only binaries fail on arm64 hosts. `--platform linux/amd64` (emulated) remains possible but isn't the default.
- Verifying a Dockerfile change needs a build on both architectures, or an emulated build of the other one.

## Alternatives considered

- **amd64 only.** Matches hosted agents, but is slow under emulation on ARM.
- **Defer.** Rejected: the owner's machine is ARM, so the Dockerfiles have to be written for it from the start.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-11-28: Accepted
