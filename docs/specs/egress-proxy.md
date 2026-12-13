# Egress proxy

Status: Ready   Wave: 1   Depends on: shared-files, interfaces §1, interfaces §4, interfaces §8, interfaces §9

## Goal

Build the `ci-sandbox-proxy` image: Squid on the pinned Ubuntu LTS, allowing only `CONNECT` to port 443 and plain HTTP to port 80 for hosts in the allowlist, refusing IP literals and everything else, never decrypting TLS. It validates the allowlist before Squid starts, logs every request in the format of interfaces §9, and produces the blocked-host report. This is the proxy half of architecture §11 step 4; the network wiring is compose-network.

## Scope

In:

- `proxy/Dockerfile`, `proxy/squid.conf`, the start script that validates `/etc/squid/allowlist.txt` (interfaces §8) and starts Squid, the health check, and `blocked-report` (interfaces §9).
- `network/allowlist.txt`, created empty with the commented examples from [docs/network.md](../network.md).
- Tests that run the proxy image alone, on a throwaway Docker network, with test allowlists and a local stub upstream named `allowed.test` (fixtures in `tests/fixtures/proxy/`), so no test needs the internet.

Out: `compose.yaml` and the end-to-end boundary cases from the verify-change skill (compose-network); printing the report after a run (host-wrapper).

## Owns

- `proxy/Dockerfile`
- `proxy/squid.conf`
- `proxy/start.sh`
- `proxy/blocked-report.sh`
- `proxy/health.sh`
- `network/allowlist.txt`
- `tests/proxy-test.bats`
- `tests/fixtures/proxy/**`

## Interface

- Build: `docker build -t ci-sandbox-proxy proxy/`.
- Mounts: allowlist at `/etc/squid/allowlist.txt` (ro); log folder at `/var/log/ci-sandbox` (rw).
- Listens on port 3128 on every attached network.
- `start.sh`: normalizes and validates the allowlist (interfaces §8: lowercase, one trailing dot stripped, then the grammar); on failure prints the per-line errors and exits 4; otherwise writes the Squid ACL and `exec`s Squid in the foreground.
- `/usr/local/bin/proxy-health` (from `health.sh`): exit 0 once Squid accepts connections.
- `/usr/local/bin/blocked-report` (from `blocked-report.sh`): the report in interfaces §9.

## Acceptance

1. HR4: `proxy/Dockerfile`'s `FROM` is `ubuntu:26.04`, and the image builds.
2. With an allowlist holding `allowed.test`, a `CONNECT allowed.test:443` through the proxy is not denied by the proxy (the tunnel is attempted).
3. A `CONNECT` to a host not on the allowlist gets HTTP 403.
4. A plain HTTP `GET http://allowed.test/` is forwarded; `GET http://other.test/` gets 403.
5. `.example.test` in the allowlist allows `example.test` and `a.b.example.test`; `example.test` alone doesn't allow `a.example.test`.
6. A `CONNECT` to an IP literal gets 403, even when that IP is the address of an allowlisted host.
7. A `CONNECT` to an allowlisted host on a port other than 443, and HTTP to a port other than 80, get 403.
8. HR2: with an empty allowlist, and with one holding only comments, every request gets 403.
9. Each invalid entry type in interfaces §8 (IPv4, IPv6, CIDR, `*.x`, URL, `host:port`, path, an empty label such as `example.com..`, a comment after an entry) makes `start.sh` exit 4 with one `allowlist: line N:` message per bad line, quoting the line as written, and Squid doesn't start.
10. `squid.conf` contains no `ssl_bump bump` and the image contains no generated CA in the sandbox's trust path (decision 0007). Any certificate Squid needs to enable `ssl-bump` peeking is generated inside the proxy image and never leaves it ([0041](../decisions/0041-check-tls-sni.md)).
11. Every request appears in `access.log` in the interfaces §9 format, with the right status.
12. `blocked-report` prints `Blocked: <host> (<n> requests)` lines, most requests first, `1 request` singular, and nothing when no request was blocked; it exits 0 either way.
13. The health check fails before Squid is listening and succeeds after.
14. `network/allowlist.txt` exists, has no active entries, and its commented examples match docs/network.md.
15. With `allowed.test` allowlisted, a `CONNECT allowed.test:443` whose TLS ClientHello carries the SNI `other.test`, or no SNI, is terminated; one whose SNI is `allowed.test` is spliced and completes, without being decrypted ([0041](../decisions/0041-check-tls-sni.md): `ssl_bump peek` at step 1, then `splice` or `terminate`; the image installs `squid-openssl`).
16. The proxy reads `network/allowlist.txt` only when it starts: changing the file while it runs doesn't change what is allowed until the next start ([0037](../decisions/0037-proxy-per-run.md)).
17. Entries are normalized before the grammar check (interfaces §8, [0058](../decisions/0058-allowlist-entries-follow-fqdn-conventions.md)): lowercased, and one trailing dot stripped. With `Allowed.TEST.` in the allowlist, a `CONNECT allowed.test:443` is allowed, and the generated Squid ACL holds only `allowed.test`.

## Stress cases

1. An allowlist with CRLF line endings is read correctly.
2. Leading and trailing whitespace and blank lines are ignored.
3. A comment after an entry on the same line (`example.com # why`) is refused with exit 4 and `allowlist: line N: 'example.com # why' is not allowed (comments go on their own line)`; the same comment on its own `#` line above the entry is accepted.
4. An allowlist file that isn't mounted makes `start.sh` exit 4 with `allowlist: /etc/squid/allowlist.txt not found`.
5. A host name of 254+ characters, or a label of 64+, is refused.
6. A `CONNECT` with a trailing dot (`allowed.test.:443`) is treated as `allowed.test`, not as a bypass.
7. 1000 denied requests to the same host give one report line with the right count.
8. The log folder not writable by Squid's user makes the start fail with exit 4, not a silent loss of logs.
9. FQDN normalization: an allowlist holding `Example.COM`, `example.com.` and `.Example.com.` starts; the first two allow exactly `example.com`, the third allows `example.com` and its subdomains, and the ACL holds them lowercased with no trailing dot. `example.com..` is refused as an empty label.

## Decisions

- [0005](../decisions/0005-egress-through-allowlist-proxy.md)
- [0006](../decisions/0006-squid-as-egress-proxy.md)
- [0007](../decisions/0007-no-tls-interception.md)
- [0008](../decisions/0008-plain-text-allowlist.md)
- [0003](../decisions/0003-pin-latest-ubuntu-lts.md)
- [0037](../decisions/0037-proxy-per-run.md)
- [0041](../decisions/0041-check-tls-sni.md)
- [0043](../decisions/0043-single-allowlist-file.md)
- [0058](../decisions/0058-allowlist-entries-follow-fqdn-conventions.md)

## Open

None.
