# AGENTS.md

**ci-sandbox** is a network-restricted Docker sandbox that runs a fully built Azure DevOps YAML pipeline (templates already expanded by ADO), a bare list of steps, or a bash script, locally, before it is pushed. No sandbox code exists yet: [docs/progress.md](docs/progress.md) has the current state.

Checks enforce the mechanical rules: Claude Code runs most of them as hooks, and CI runs all of them for everyone. Run them yourself before you call a change done: `tests/run-all.sh`, `scripts/check-docs.sh`, `scripts/check-tests.sh --all`, `scripts/check-guards.sh`, `scripts/check-conventions.sh`, `scripts/check-lint.sh`, `scripts/check-shell.sh`, `scripts/check-red.sh --all`. **Never weaken a test, check, hook or guard to get past it.**

## Requirements for the sandbox

Each becomes a test before the code that meets it. Detail, read when the work touches it:

| Reference | Covers |
| --- | --- |
| [docs/architecture.md](docs/architecture.md) | Design, components, runner rules (§4.3), security model, open questions |
| [docs/network.md](docs/network.md) | The allowlist file, proxy settings, blocked-host report |
| [docs/layout.md](docs/layout.md) | Where each planned file goes |
| [customize-toolchain](.claude/skills/customize-toolchain/SKILL.md) | The `Dockerfile`, build args, runtime installs with sudo |

1. **Docker is the sandbox:** the `Dockerfile` here (`ubuntu` LTS, toolchain customized in the Dockerfile) plus an egress proxy, run with Docker Compose. No VMs, nested containers or other runtimes. Images are `ci-sandbox` and `ci-sandbox-proxy`.
2. **Outbound access only to hosts in `network/allowlist.txt`, enforced by the network:** the sandbox sits on an internal network with no route out, and its only way out is the proxy. Proxy variables alone are not enforcement: the step user has sudo. An empty allowlist means fully offline.
3. **Allowlist entries** are domain names, optionally with a leading dot for subdomains (`.github.com`). No other wildcards, IPs, CIDRs, URLs or ports. Only ports 80 and 443. The proxy filters by `CONNECT` host name and never decrypts TLS.
4. **Steps run as a non-root user with passwordless sudo** (`NOPASSWD: ALL`), as on hosted agents. Never remove sudo to harden: the network is the boundary.
5. **One entry point and one runner:** `run-sandbox pipeline <file>` (primary), `run-sandbox steps <file>`, `run-sandbox script <file> [args...]`. Host wrappers work from Git Bash, WSL, Linux, macOS and PowerShell 5.1+; the owner develops on Windows.
6. **Bash steps only:** `bash:`, `script:`, `checkout: self` and `checkout: none`. Every other step (every `task:`, even `Bash@3`, and `publish:`, `download:`, `pwsh:`, `powershell:`) is rejected before anything runs. No flag skips them. Unsupported YAML fails with a message naming the key, never silently.
7. **Input is fully built:** never expand templates or evaluate `${{ }}`.
8. **A failing step fails the run** with a non-zero exit code. The workspace mounts at `/__w/1/s`; artifacts go under `/__w/1/a`.
9. Never run the real ADO agent, and never install or fetch anything in the sandbox's own code.

## How to work

- **Test first:** write a failing bats test (`tests/<name>-test.bats`), see it fail for the right reason, then write the artifact. If a test can't run (for example, no Docker), say the change is not verified.
- **Work in a worktree and branch, never on `main`.** Commit when the checks pass, then merge into local `main` when they pass there. Never push unless asked.
- **The owner decides.** Never resolve an item under "Awaiting the repository owner" in progress.md, or a Proposed decision record; add new questions there. Record each owner decision as a record in [docs/decisions/](docs/decisions/README.md) (decided records are append-only). Never add allowlist entries yourself.
- **Ask before** downloads, network access beyond what's approved, pushing, or deleting history.
- **Planning sessions change docs only.**
- **Finish a session** by making progress.md true again and appending to [docs/session-log.md](docs/session-log.md) (until decision 0033's per-session files are built). Record abandoned approaches in [docs/failures.md](docs/failures.md) with `bash .claude/hooks/failure-hook.sh note "<requirement>" "<what failed>"`.
