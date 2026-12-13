# Network allowlist

**Status:** Binding rules (decision 0028), moved out of `AGENTS.md`. Nothing here is built yet.
**Last updated:** 2026-12-13

How the sandbox's outbound access is limited to the hosts in `network/allowlist.txt`. This file holds the rules from `AGENTS.md` hard requirements 2 and 3 in detail. If it ever disagrees with [AGENTS.md](../AGENTS.md), `AGENTS.md` wins. The proxy design is in [architecture.md §4.2](architecture.md#42-proxy-image-proxydockerfile-proxysquidconf), and the security model is in [architecture.md §7](architecture.md#7-security-model).

## How it works

```text
 ┌──────────────┐  internal network   ┌──────────────┐  egress network
 │   sandbox    │ ──(no gateway)────▶ │ egress proxy │ ──────────────▶ allowlisted hosts
 │  runs steps  │  HTTP(S)_PROXY      │   (Squid)    │
 └──────────────┘                     └──────────────┘
```

- `compose.yaml` defines two Docker networks:
  - `sandbox-internal`, created with `internal: true`, so it has no route out.
  - `egress`, a normal bridge network.
- Every **sandbox** container (one per job) is attached only to `sandbox-internal`.
- The **proxy** container is attached to both networks. It runs Squid with TLS support, built from `proxy/Dockerfile` on the same Ubuntu LTS base. `run-sandbox` starts it at the beginning of each run and removes it at the end ([0037](decisions/0037-proxy-per-run.md)).
- The sandbox image sets `HTTP_PROXY`, `HTTPS_PROXY` and `NO_PROXY` (plus the lowercase versions) to point at the proxy. It also configures apt through `/etc/apt/apt.conf.d/` and git through the system gitconfig, so those tools work under `sudo` too.
- The sandbox can't resolve external DNS names. The proxy resolves them on its side. This is intended, because it means a tool that skips the proxy fails at the DNS step.

## The allowlist file

`network/allowlist.txt` is the single source of truth, and the only allowlist: there are no profiles, no extra list files and no per-run flag that adds hosts ([0043](decisions/0043-single-allowlist-file.md)). Changes to it go through code review like any other change.

```text
# One domain per line. Lines starting with # are comments.
# A leading dot also matches subdomains: .github.com matches api.github.com.
# Keep a comment above each entry saying why it is needed.

# Ubuntu packages, for `sudo apt-get install` at runtime
# archive.ubuntu.com
# security.ubuntu.com
```

Rules for the allowlist:

- **It ships empty**, with entries commented out as examples. The default is fully offline.
- Entries are **domain names only**: no IP addresses, CIDR ranges, `*` or full URLs. The proxy must refuse to connect to an IP literal.
- Entries follow FQDN conventions ([0058](decisions/0058-allowlist-entries-follow-fqdn-conventions.md)): they are lowercased, and one trailing dot is stripped (`Example.COM.` is `example.com`), before they are checked. An empty label (`example.com..`) and a comment after an entry on the same line are refused; put the reason on a `#` line above.
- Only ports **80 and 443** are allowed, through HTTP and HTTPS `CONNECT`. No other ports and no other protocols.
- The proxy filters HTTPS by the host name in the `CONNECT` request, **and** by the TLS SNI: it peeks at the ClientHello, splices the connection when the SNI is on the allowlist, and terminates it when the SNI is missing or isn't ([0041](decisions/0041-check-tls-sni.md)). It does **not** decrypt TLS (no `bump`), and it must not install its own CA in the sandbox.
- The proxy reads the file when it starts, once per run, so each run uses the file as it is when the run starts.

## Seeing what was blocked

The proxy logs each request it denies, including connections terminated by the SNI check. When a run finishes, before removing the proxy, `run-sandbox` prints the unique blocked host names, for example `Blocked: registry.npmjs.org (3 requests)`, so users know what they might need to add. It never adds them automatically.
