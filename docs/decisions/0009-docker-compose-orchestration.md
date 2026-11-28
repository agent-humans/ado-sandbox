# 0009. Use Docker Compose to run the sandbox and proxy

- **Date:** 2026-11-27
- **Area:** platform
- **Deciders:** Repository owner
- **Supersedes:** none

## Context

Two containers ([0002](0002-docker-container-as-sandbox.md), [0006](0006-squid-as-egress-proxy.md)) and two networks have to be created consistently from both a Bash and a PowerShell wrapper.

## Decision

Define the services and networks in `compose.yaml`, with project name `ci-sandbox`. The wrappers call `docker compose`.

## Consequences

- One declarative file holds the network design, which makes it easy to review and to test.
- Requires Docker Compose v2, which ships with Docker Desktop and current Docker Engine.

## Alternatives considered

- **Plain `docker run` with scripted network setup.** Rejected: the logic would be duplicated in two wrapper languages.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-11-27: Accepted
