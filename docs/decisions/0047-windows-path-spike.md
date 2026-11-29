# 0047. Spike Windows path handling before building the wrappers

- **Date:** 2026-11-28
- **Area:** dev-experience
- **Deciders:** Repository owner
- **Supersedes:** none

## Context

Docker Desktop on Windows needs care with bind-mount paths from PowerShell and Git Bash: MSYS path conversion, `MSYS_NO_PATHCONV`, drive letters, and CRLF. Open question 8 in `docs/architecture.md` asked whether to check this with a spike before building the wrappers.

## Decision

Before build step 5 (the wrappers), run a short spike on the owner's Windows machine. It checks, from both Git Bash and PowerShell 5.1+: a read-only workspace mount, a read-write results folder mount, and the paths passed to `docker compose run`. The spike is throwaway, not committed code. Its findings go into `docs/architecture.md` §4.4, and any choice it forces gets its own decision record. The wrapper tests are then written from those findings.

## Consequences

- The wrappers are designed around measured behavior, not guesses.
- The spike needs the Windows machine with Docker running, so it waits on the owner.

## Alternatives considered

- **Handle it in the wrapper tests.** No separate step, but the wrapper design might have to change after the tests are written.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-11-28: Accepted
