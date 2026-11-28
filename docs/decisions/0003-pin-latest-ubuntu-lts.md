# 0003. Pin the base image to the latest Ubuntu LTS

- **Date:** 2026-11-27
- **Area:** platform
- **Deciders:** Repository owner
- **Supersedes:** none

## Context

Microsoft-hosted Linux agents run Ubuntu LTS. Results in the sandbox should carry over to CI, and builds should be reproducible.

## Decision

Use the latest Ubuntu LTS image, pinned by version tag (currently `ubuntu:26.04`), for both the sandbox and the proxy image. Never use `ubuntu:latest`. Moving to a new LTS is a deliberate change, but a routine version bump doesn't need a new record.

## Consequences

- Builds are reproducible.
- Someone has to bump the version when a new LTS ships.

## Alternatives considered

- **`ubuntu:latest`.** Rejected: it changes under you, so builds aren't reproducible.
- **Interim releases (for example 26.10).** Rejected: hosted agents use LTS releases.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-11-27: Accepted
