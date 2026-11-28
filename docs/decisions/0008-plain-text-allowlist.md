# 0008. Keep the allowlist as a plain-text domain list in the repository

- **Date:** 2026-11-27
- **Area:** network
- **Deciders:** Repository owner
- **Supersedes:** none

## Context

Outbound access must be explicit and reviewed. The list should be easy to read in a diff.

## Decision

The allowlist is `network/allowlist.txt`: one domain per line, `#` comments, and a leading dot to include subdomains. Domain names only: no IP addresses, CIDR ranges, `*` or URLs. Ports 80 and 443 only. It ships empty, with examples commented out. Changes go through code review.

## Consequences

- Every outbound host is visible and justified in the repository.
- No per-run or per-pipeline allowlists yet. Named profiles are an open question in `docs/architecture.md`.

## Alternatives considered

- **YAML with per-host metadata.** More structure than needed, and harder to read in diffs.
- **Allowlists passed per run.** Rejected: bypasses review.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-11-27: Accepted
