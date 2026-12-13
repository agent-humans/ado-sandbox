# Compose network

Status: Draft   Wave: 2   Depends on: sandbox-image, egress-proxy, interfaces §1, interfaces §3, interfaces §7, interfaces §13

## Goal

Write `compose.yaml` so the sandbox reaches the outside world only through the proxy: the sandbox on the internal network with no route out, the proxy on both networks, no privileges or network capabilities for the sandbox, the workspace mounted read-only, and each job's container limited to the CPU and memory the runner passes. Prove every network boundary case in the verify-change skill with `tests/network-test.bats`. This is the wiring half of architecture §11 step 4.

## Scope

In:

- `compose.yaml` as in interfaces §7, reading the variables in interfaces §3.
- `tests/network-test.bats` for every case in verify-change item 2 and every invariant in architecture §7.
- A test setup that needs no internet: a Compose override adding a stub upstream `allowed.test` on the `egress` network (HTTP on 80, TLS on 443 with a throwaway certificate), and a test allowlist naming it.

Out: the proxy's own policy and log format (egress-proxy); the image (sandbox-image); starting and stopping runs, run folders and the report (host-wrapper).

## Owns

- `compose.yaml`
- `tests/network-test.bats`
- `tests/helpers/network.bash`
- `tests/fixtures/network/**`

## Interface

- `docker compose -p <project> -f compose.yaml [-f tests/fixtures/network/upstream.yaml] ...`, with the services, networks, mounts and variables in interfaces §3 and §7.
- `tests/helpers/network.bash` provides `start_test_stack` (build, set a temporary `CI_SANDBOX_RUN_DIR` and `CI_SANDBOX_ALLOWLIST`, `up -d --wait proxy upstream`), `run_in_sandbox <cmd...>` (`docker compose run --rm --entrypoint bash sandbox -lc ...` as `vsts`), and `stop_test_stack`.

## Acceptance

1. `docker compose config` succeeds with the required variables set, and fails naming the variable when `CI_SANDBOX_WORKSPACE`, `CI_SANDBOX_JOB_DIR` or `CI_SANDBOX_ARTIFACTS_DIR` is unset.
2. `docker compose build` builds both images.
3. HR3: the `sandbox` service is attached to `sandbox-internal` only, and `sandbox-internal` has `internal: true` (`docker inspect`).
4. HR7: the sandbox container is not privileged, has `NET_ADMIN` and `NET_RAW` dropped, no added capabilities, and no Docker socket mount (`docker inspect`).
5. HR2: inside the sandbox, `curl https://allowed.test` (stub upstream, test allowlist) succeeds through the proxy.
6. HR2: `curl https://other.test` fails with a proxy denial (403).
7. HR3: `curl --noproxy '*' https://allowed.test` fails: no direct route.
8. `curl https://<IP of allowed.test>` fails, through the proxy and directly.
9. `curl` to `allowed.test` on a port other than 80 or 443 fails.
10. HR3, HR7: as root through `sudo`, with every proxy variable unset, `curl https://allowed.test` still fails.
11. The sandbox can't resolve external names: `getent hosts allowed.test` fails inside the sandbox.
12. HR2: with an empty test allowlist, every outbound request from the sandbox fails.
13. The workspace is mounted at `/__w/_ci/source` and is read-only, even as root through `sudo` ([0040](../decisions/0040-fresh-workspace-copy-per-job.md)); nothing is mounted at `/__w/1/s`; `/__w/_ci/job` and `/__w/1/a` write through to the job's folders in `<run-dir>` (interfaces §10).
14. `/packages` exists, read-only, only when `CI_SANDBOX_PACKAGES` is set.
15. The proxy's access log appears at `<run-dir>/proxy/access.log` on the host.
16. `docker compose down` removes both networks and the proxy container.
17. With no `CI_SANDBOX_CPUS` or `CI_SANDBOX_MEMORY`, a sandbox container is limited to 2 CPUs and 7 GB (`docker inspect`: `NanoCpus` 2000000000, `Memory` 7516192768); with them set, to their values ([0044](../decisions/0044-hosted-agent-resource-limits.md)). The proxy is not limited.
18. `compose.yaml` sets `name: ci-sandbox`; started with `-p ci-sandbox-2`, every container and network belongs to project `ci-sandbox-2` ([0052](../decisions/0052-own-compose-project-per-concurrent-run.md)).
19. `compose.yaml` passes every `CI_SANDBOX_CONN_*` variable of interfaces §13.2 to the `sandbox` service by name only, with no value in the file, and to no other service; `docker compose config` with them set shows them on `sandbox` only.

## Stress cases

1. As root, `ip route add` and `iptables` fail inside the sandbox (no `NET_ADMIN`).
2. As root, raw sockets (`ping` to the proxy) fail (no `NET_RAW`).
3. A request through the proxy's `egress` address from the sandbox is impossible (the sandbox can't see `egress`).
4. The sandbox starts only after the proxy's health check passes.
5. Two test stacks with different project names (`ci-sandbox`, `ci-sandbox-2`) run at once without sharing networks or proxies, and `down` on one leaves the other running.
6. A workspace path with spaces mounts correctly.
7. HTTP to `allowed.test` with a `Host:` header naming another host is denied.

## Decisions

- [0005](../decisions/0005-egress-through-allowlist-proxy.md)
- [0009](../decisions/0009-docker-compose-orchestration.md)
- [0010](../decisions/0010-project-name-ci-sandbox.md)
- [0037](../decisions/0037-proxy-per-run.md)
- [0040](../decisions/0040-fresh-workspace-copy-per-job.md)
- [0044](../decisions/0044-hosted-agent-resource-limits.md)
- [0052](../decisions/0052-own-compose-project-per-concurrent-run.md)

## Open

1. **Test upstream.** Use a local stub `allowed.test` on the `egress` network (no internet in tests, as proposed here), or a real known host, as the verify-change skill's wording suggests?
2. **The allowlist override.** `CI_SANDBOX_ALLOWLIST` lets tests use their own allowlist. Should the wrapper refuse it outside tests, given [0043](../decisions/0043-single-allowlist-file.md) allows no per-run flag that adds hosts?
