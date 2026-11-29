# 0037. Start and stop the egress proxy with each run

- **Date:** 2026-11-28
- **Area:** network
- **Deciders:** Repository owner
- **Supersedes:** none

## Context

Open question 1 in `docs/architecture.md`: should the proxy live for one run, or stay up across runs? A long-lived proxy is faster to start, but concurrent runs would share it and its log, and it could drift from `network/allowlist.txt` until restarted.

## Decision

`run-sandbox` starts the proxy at the beginning of every run and stops it (`docker compose down`) at the end, whether the run passed, failed or was interrupted. The proxy reads `network/allowlist.txt` when it starts, so every run uses the allowlist as it is at that moment. The blocked-host report reads that run's proxy log before the proxy is removed.

## Consequences

- Every run starts from a known proxy state, and its log holds only that run's requests. No restart-on-change logic is needed.
- Each run pays the proxy's startup time (expected to be a second or two).
- The wrapper must stop the proxy on every exit path, including Ctrl+C.
- Concurrent runs with the same Compose project name would still collide. That stays an open question.

## Alternatives considered

- **A long-lived proxy.** Faster, but it needs per-run log separation, restarts when the allowlist changes, and cleanup of stale proxies.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-11-28: Accepted
