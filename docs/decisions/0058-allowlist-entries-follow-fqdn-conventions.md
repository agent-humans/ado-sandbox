# 0058. Allowlist entries follow FQDN conventions

- **Date:** 2026-12-13
- **Area:** network
- **Deciders:** Repository owner
- **Supersedes:** none

## Context

The allowlist is a plain-text list of domain names ([0008](0008-plain-text-allowlist.md)), validated by the proxy before Squid starts. The egress-proxy spec asked whether uppercase entries and trailing comments should be normalized or refused. The owner answered on 2026-12-13.

## Decision

The proxy normalizes each entry, then checks it against the grammar in `docs/specs/interfaces.md` §8:

1. **Lowercase.** Entries are lowercased, because DNS names are case-insensitive (RFC 4343). `Example.COM` is `example.com`.
2. **One trailing dot is stripped,** as in a fully qualified name: `example.com.` is `example.com`, and `.Example.com.` is `.example.com`.
3. **Then the grammar.** An empty label is refused, including `example.com..` (two trailing dots).
4. **Trailing comments stay refused.** `example.com # why` is an error; the reason goes on a `#` line above the entry.

## Consequences

- Entries copied from DNS tools or documentation, in any case and with a root dot, work as written.
- Comparison is always lowercase, so the proxy's ACL and the blocked-host report use one spelling.
- A trailing comment fails the start with a clear message, instead of being half-read.

## Alternatives considered

- **Refuse uppercase entries.** Not chosen by the owner: DNS is case-insensitive, so the refusal would only be friction.
- **Allow trailing comments.** Not chosen by the owner: one form, comments on their own line, is easier to read and to check.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-12-13: Accepted
