# 0006. Use Squid as the egress proxy

- **Date:** 2026-11-27
- **Area:** network
- **Deciders:** Repository owner
- **Supersedes:** none

## Context

The egress proxy ([0005](0005-egress-through-allowlist-proxy.md)) needs to allow or deny by domain name, handle HTTPS `CONNECT`, and log denied requests so users can see what was blocked.

## Decision

Use Squid, installed from the Ubuntu LTS packages in `proxy/Dockerfile`, with a deny-by-default policy built from the allowlist.

## Consequences

- Mature domain matching (`dstdomain`) and clear access logs.
- Squid configuration is verbose. Changes to `proxy/squid.conf` are limited to maintainers.

## Alternatives considered

- **tinyproxy.** Simpler, but weaker domain filtering for `CONNECT`.
- **Envoy.** Powerful, but much more configuration for this need.
- **A custom proxy.** More code to own and secure.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-11-27: Accepted
