# Network allowlist

**Status:** Binding rules (decision 0028), moved out of `AGENTS.md`. Nothing here is built yet.
**Last updated:** 2026-11-28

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
- The **sandbox** container is attached only to `sandbox-internal`.
- The **proxy** container is attached to both networks. It runs Squid, built from `proxy/Dockerfile` on the same Ubuntu LTS base.
- The sandbox image sets `HTTP_PROXY`, `HTTPS_PROXY` and `NO_PROXY` (plus the lowercase versions) to point at the proxy. It also configures apt through `/etc/apt/apt.conf.d/` and git through the system gitconfig, so those tools work under `sudo` too.
- The sandbox can't resolve external DNS names. The proxy resolves them on its side. This is intended, because it means a tool that skips the proxy fails at the DNS step.

## The allowlist file

`network/allowlist.txt` is the single source of truth. Changes to it go through code review like any other change.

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
- Only ports **80 and 443** are allowed, through HTTP and HTTPS `CONNECT`. No other ports and no other protocols.
- The proxy filters HTTPS by the host name in the `CONNECT` request. It does **not** decrypt TLS, and it must not install its own CA in the sandbox.
- The proxy reads the file when it starts. `run-sandbox` restarts the proxy when the file has changed since the last run.

## Seeing what was blocked

The proxy logs each request it denies. When a run finishes, `run-sandbox` prints the unique blocked host names, for example `Blocked: registry.npmjs.org (3 requests)`, so users know what they might need to add. It never adds them automatically.
