# 0041. Check the TLS SNI against the allowlist, without decrypting

- **Date:** 2026-11-28
- **Area:** network
- **Deciders:** Repository owner
- **Supersedes:** none (adds to [0007](0007-no-tls-interception.md))

## Context

[0007](0007-no-tls-interception.md) filters HTTPS by the host name in `CONNECT` and never decrypts. A client can name an allowlisted host in `CONNECT` and then send a different server name (SNI) in its TLS handshake. A CDN that serves both names then routes the connection to the unlisted site. Open question 2 in `docs/architecture.md` asked whether Squid should check the SNI.

## Decision

- Squid peeks at the TLS ClientHello (`ssl_bump peek` at step 1) and then either **splices** the connection, when the SNI matches the allowlist, or **terminates** it, when the SNI is missing or doesn't match.
- The proxy never uses the `bump` action: no TLS is decrypted, and no CA certificate is ever installed in the sandbox ([0007](0007-no-tls-interception.md) still holds). If Squid needs a certificate to enable `ssl-bump` on its port, it is generated inside the proxy image, never leaves it, and is never used to decrypt.
- This becomes a §7 invariant with a test in `tests/network-test.bats`: a `CONNECT` to an allowlisted host with an SNI that isn't allowlisted fails.

## Consequences

- Closes SNI-based fronting. **Host-header fronting stays open:** a client can send an allowlisted SNI and then ask for a different site in the encrypted HTTP `Host` header. Only decryption could see that, and decryption is ruled out. §7 says so.
- The proxy needs a Squid build with TLS support (on Ubuntu, `squid-openssl` rather than `squid`) and more configuration.
- Clients that send no SNI fail. That is rare for HTTPS clients and intended.

## Alternatives considered

- **Keep `CONNECT`-only filtering and document the gap.** Simpler, but leaves SNI fronting open.
- **Full TLS interception.** Ruled out by `AGENTS.md` and 0007.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-11-28: Accepted
