# 0043. Keep one allowlist file; no profiles

- **Date:** 2026-11-28
- **Area:** network
- **Deciders:** Repository owner
- **Supersedes:** none

## Context

Open question 4 in `docs/architecture.md`: should there be several named allowlists (for example one for apt and one for GitHub) that each run opts into, or one file?

## Decision

`network/allowlist.txt` stays the only allowlist ([0008](0008-plain-text-allowlist.md)). There are no allowlist profiles, no extra allowlist folder, and no per-run flag that adds hosts.

## Consequences

- What any run can reach is visible in one reviewed file.
- A host needed by one pipeline is reachable by every run while it is listed. Keep the list small, and comment each entry.

## Alternatives considered

- **Named profiles that runs opt into.** More flexible, but harder to audit, and adds a flag and a folder to validate.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-11-28: Accepted
