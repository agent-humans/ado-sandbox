# 0050. Run the test suite on the host

- **Date:** 2026-11-28
- **Area:** testing
- **Deciders:** Repository owner
- **Supersedes:** none

## Context

The tests drive `docker compose` and `bin/run-sandbox`. On Windows, running them on the host means Git Bash and its path quirks. Open question 12 in `docs/architecture.md` asked whether a `ci-sandbox-test` image should run bats instead. That image would need the Docker socket.

## Decision

The bats suite runs on the host, in Bash (Git Bash on Windows), as `docs/architecture.md` §4.5 describes. There is no test image. Windows path quirks are handled once, in `tests/helpers/common.bash` (for example `win_path`), informed by the Windows spike ([0047](0047-windows-path-spike.md)).

## Consequences

- No container ever gets the Docker socket.
- The tests exercise the same wrappers users run, on the same host.
- Test helpers must handle Git Bash paths, and the suite has to be run on Windows to be verified there.

## Alternatives considered

- **A `ci-sandbox-test` image with the Docker socket.** The same environment everywhere, but a container gets near-root access to the host.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-11-28: Accepted
