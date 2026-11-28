# 0007. Filter HTTPS by host name without decrypting it

- **Date:** 2026-11-27
- **Area:** network
- **Deciders:** Repository owner
- **Supersedes:** none

## Context

The proxy has to decide whether to allow HTTPS requests. It can either read the host name from the `CONNECT` request, or decrypt the traffic with its own certificate authority.

## Decision

Filter HTTPS by the host name in `CONNECT`. Never decrypt TLS, and never install a proxy CA in the sandbox.

## Consequences

- Tools behave as they do in CI, with no certificate trust problems.
- Domain fronting through an allowlisted CDN is possible. Peeking at the TLS SNI without decrypting is listed as an open question in `docs/architecture.md`.

## Alternatives considered

- **TLS interception with a sandbox CA.** Rejected: breaks certificate pinning, changes tool behavior, and adds a CA to manage.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-11-27: Accepted
