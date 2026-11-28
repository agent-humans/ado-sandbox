# 0005. Allow outbound traffic only through an allowlist proxy

- **Date:** 2026-11-27
- **Area:** network
- **Deciders:** Repository owner
- **Supersedes:** none

## Context

The sandbox was first planned with no network access at all. Some pipelines legitimately need a few hosts (for example package mirrors). Because steps can become root ([0004](0004-non-root-user-with-sudo.md)), controls inside the container can be undone by the step itself.

## Decision

Put the sandbox on a Docker network created with `internal: true`, which has no route out. Its only way out is a forward proxy container that is also attached to a normal bridge network. The proxy allows only hosts on the allowlist ([0008](0008-plain-text-allowlist.md)). An empty allowlist means fully offline.

## Consequences

- Enforcement survives root in the container: there is no route and no external DNS, whatever the step does.
- Tools that ignore proxy settings fail, so the image has to configure the proxy for common tools.
- Allowing a host also allows sending data to it.

## Alternatives considered

- **`--network none` only.** Rejected: no way to allow any host.
- **iptables rules inside the container.** Rejected: root in the container can remove them.
- **Host firewall rules.** Rejected: different on every host OS.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-11-27: Accepted
