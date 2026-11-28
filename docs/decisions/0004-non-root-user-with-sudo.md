# 0004. Run steps as a non-root user with passwordless sudo

- **Date:** 2026-11-27
- **Area:** sandbox
- **Deciders:** Repository owner
- **Supersedes:** none

## Context

Microsoft-hosted agents run steps as a non-root user that has passwordless sudo. Pipelines often rely on `sudo apt-get install` and similar commands.

## Decision

Steps run as the user `vsts`, configured with `NOPASSWD: ALL` in `/etc/sudoers.d/`. The container is never privileged and gets no added capabilities, in particular no `NET_ADMIN` or `NET_RAW`.

## Consequences

- Scripts behave as they do on hosted agents, including permission problems that only appear as non-root.
- Steps can become root inside the container. The security boundary is therefore the network design ([0005](0005-egress-through-allowlist-proxy.md)), not the user account.

## Alternatives considered

- **Root by default.** Rejected: hides permission bugs that would appear in CI.
- **Non-root without sudo.** Rejected: breaks pipelines that install software.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-11-27: Accepted
