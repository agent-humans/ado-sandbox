# AGENTS.md

Guidance for AI coding agents (and humans) working in this repository. This file is the source of truth and the index, kept under 100 lines ([0028](docs/decisions/0028-agents-md-index-under-100-lines.md)). The docs and skills it links are binding too. If one disagrees with this file, this file wins.

## Purpose

This repository, **ci-sandbox**, builds a **network-restricted Docker sandbox** for testing CI pipeline work locally. The first supported format is Azure DevOps (ADO) pipelines. The sandbox:

- is a **Docker container**, defined by the `Dockerfile` in this repository, built on the **latest Ubuntu LTS** image, with a **toolchain you customize in the Dockerfile**;
- gives the step user **passwordless `sudo`**, as Microsoft-hosted agents do;
- has **no outbound network access**, except to the hosts on an **allowlist kept in this repository**;
- mimics an ADO Linux agent closely enough that scripts behave as they would on a real agent;
- **primary goal:** runs a **fully built ADO YAML pipeline** (templates already expanded by ADO) end to end. It also runs a single **bash script** or a bare list of **YAML steps**. It runs **bash steps only**: ADO tasks are not supported.

It does **not** connect to Azure DevOps or register an agent. It is a local harness for checking that pipelines work before they are pushed.

## Index

| Doc | Covers |
| --- | --- |
| [agent-sessions/](agent-sessions/README.md) | One file per session: goal, done, verified, failed attempts, learned, handoff, shell writes ([0033](docs/decisions/0033-one-file-per-session-no-shared-files.md)) |
| `docs/awaiting/`, `docs/issues/` | One file per question for the owner, and per known issue. Closed by deleting the file. `bash scripts/session.sh recent` lists them |
| [docs/architecture.md](docs/architecture.md) | Design, components, runner rules (§4.3), run flow, security model, key decisions, open questions |
| [docs/network.md](docs/network.md) | The network allowlist: networks, proxy settings, allowlist file rules, blocked-host report |
| [docs/layout.md](docs/layout.md) | The expected repository layout |
| [docs/specs/](docs/specs/README.md) | Build specs: one per component, the task table (waves, dependencies, owned files) and shared interfaces ([0054](docs/decisions/0054-build-specs-in-docs-specs.md)) |
| [docs/decisions/](docs/decisions/README.md) | Decision records. **Proposed** records are drafts; decided records are **append-only** ([0026](docs/decisions/0026-proposed-drafts-accepted-append-only.md)) |

| Skill | Read it before |
| --- | --- |
| [update-docs](.claude/skills/update-docs/SKILL.md) | Changing this file, `docs/` or a skill, or recording a decision. It holds the session, decision-record, check and hook rules |
| [test-first](.claude/skills/test-first/SKILL.md) | Writing or changing any artifact, or fixing a bug. It holds the bats conventions, coverage enforcement and failure recording |
| [customize-toolchain](.claude/skills/customize-toolchain/SKILL.md) | Editing the `Dockerfile`, adding build args or tools, derived images, runtime installs with sudo |
| [verify-change](.claude/skills/verify-change/SKILL.md) | Calling any change done, committing, or reporting it as verified |

## Every session

No file is edited by every session ([0033](docs/decisions/0033-one-file-per-session-no-shared-files.md)). Current state is generated: `scripts/doctor.sh`, `git`, `tests/run-all.sh`.

1. **Start:** run `bash scripts/session.sh recent` (a SessionStart hook does it): the latest handoffs and failed attempts on every local branch, then the open `docs/awaiting/` and `docs/issues/` items. Then `bash scripts/session.sh new` creates your session file in `agent-sessions/`.
2. **Finish:** fill in every section of your session file, commit the work, run `bash scripts/session.sh head`, and commit the session file. `bash scripts/session.sh check` (a Stop hook) blocks until a branch with changes has a filled-in session file whose `head` matches. Edit only your own session file.

**Rules that always apply** (details in the skills):

- **Test first:** every requirement gets a failing test before the artifact that meets it ([0016](docs/decisions/0016-test-first.md)). Never weaken, skip or delete a test to make an artifact pass. If a test can't run (for example, there's no Docker), say the change is not verified.
- **Docs:** every docs update starts here and flows down through `docs/` and the skills. Any change to scope, requirements or design that settles a question needs a decision record.
- **Failures:** failed implementation attempts go in your session file's "Failed attempts" section; the failure hook adds failed green runs ([0021](docs/decisions/0021-failures-are-implementation-failures.md), 0033). Run tests directly, not piped, so their exit code reaches the hook.
- **Enforcement:** `scripts/check-docs.sh`, `scripts/check-tests.sh --all`, `scripts/check-guards.sh`, `scripts/check-lint.sh` and `scripts/session.sh check` run through Claude Code hooks ([0023](docs/decisions/0023-guard-enforcement-and-prove-red.md), [0027](docs/decisions/0027-hooks-in-claude-hooks.md)). Other agents run them, and `tests/run-all.sh`, themselves. **Never remove or weaken a guard, hook or check to get past it.**

## Working with the repository owner

- **Planning days stay planning.** When the owner says a session is for planning, change docs only: no artifacts, no builds.
- **Ask before anything outward-facing or hard to undo:** downloads, network access beyond what's already approved, pushing, and deleting or resetting history files.
- **The owner's questions are the owner's.** Never resolve an item in `docs/awaiting/`, an open question in `docs/architecture.md` §10, or a Proposed decision record. Add a new question as a file in `docs/awaiting/`. If work has to build on a Proposed decision, say so, and record it in your session file.
- **Record decisions.** Any choice the owner makes about scope, design or process becomes a decision record, through the update-docs skill.
- **Answer questions directly and briefly.** Offer pages or extra work in one line, rather than producing them unasked.
- **Change repository files with the Edit and Write tools, not shell commands** (`sed -i`, redirects, scripts that write files). Shell writes skip the hooks that check each change. A shell write is allowed only as a repair the hooks can't allow, for example fixing a broken checker. Explain it in your session file's "Shell writes".
- **Work in a worktree, never on `main`.** Each change gets its own git worktree and branch (`orca worktree create`, or `git worktree add`), created before the first edit ([0031](docs/decisions/0031-work-in-worktrees-merge-locally.md)).
- **Commit at the end of a change** once all checks pass, with the attribution trailer. Then merge the branch into local `main` once the verify-change checks pass there. Never push without being asked.

## Hard requirements

These are non-negotiable. Do not weaken them to make something easier.

1. **Docker is the sandbox.** The sandbox is a Docker image built from this repository's `Dockerfile`, plus the egress proxy, run with Docker Compose. Do not add other isolation layers (VMs, nested containers) or a second container runtime.
2. **Outbound access only to allowlisted hosts.** At runtime, the sandbox can reach only the hosts listed in [`network/allowlist.txt`](network/allowlist.txt). Everything else is blocked. When the allowlist is empty, the sandbox is fully offline. Rules: [docs/network.md](docs/network.md).
3. **Enforced by the network, not by convention.** The sandbox container must have no route to the internet. Its only way out is the egress proxy. Setting `HTTP_PROXY` alone is not enforcement, because any process can ignore it, and the step user has sudo.
4. **Latest Ubuntu LTS base.** Use `ubuntu:<current LTS>` (currently `ubuntu:26.04`) for both the sandbox and the proxy image. Pin the version tag, not `latest`, so builds are reproducible. Bump it on purpose when a new LTS ships.
5. **Three input modes**, all handled by one entry point and one runner (rules: [docs/architecture.md §4.3](docs/architecture.md#43-entry-point-and-pipeline-runner)):
   - **Primary:** a fully built pipeline: `run-sandbox pipeline ./path/to/pipeline.full.yml`
   - A bare list of steps: `run-sandbox steps ./path/to/steps.yml`
   - A bash script: `run-sandbox script ./path/to/script.sh [args...]`
6. **Bash steps only.** Only `bash:` and `script:` steps run, plus `checkout: self` and `checkout: none`. Every other step, including every `task:` (even `Bash@3` and `CmdLine@2`), `publish:`, `download:`, `pwsh:` and `powershell:`, is rejected before anything runs. There is no flag to skip rejected steps. ADO tasks will never be supported.
7. **Non-root user with passwordless sudo.** Steps run as an unprivileged user (for example `vsts`) that is configured with `NOPASSWD: ALL` in `/etc/sudoers.d/`, as on hosted agents. Steps must not run as root by default. Sandbox containers must not use `--privileged` and must not get the `NET_ADMIN` or `NET_RAW` capabilities.
8. **Exit codes propagate.** A failing step fails the run with a non-zero exit code, matching ADO semantics.

## Conventions

- **Shell scripts:** `#!/usr/bin/env bash` with `set -euo pipefail`. Must pass `scripts/check-shell.sh` (ShellCheck 0.10+, installed on the host: [0035](docs/decisions/0035-shellcheck-on-the-host.md)).
- **Python:** standard library plus `pyyaml` only. Python 3.12+ type hints. The host needs both to run anything, because the runner runs there.
- **Tests:** bats-core only, installed with pnpm from its GitHub tags ([0019](docs/decisions/0019-bats-core-for-tests.md), [0034](docs/decisions/0034-install-bats-from-github-tags.md)). No Python test frameworks.
- **Lint and format:** Biome checks every file type it supports except Markdown (`biome.json`), run with `pnpm lint` (`scripts/check-lint.sh`) ([0030](docs/decisions/0030-lint-and-format-with-biome.md)).
- **Host wrappers** must work from Git Bash, WSL, Linux and macOS (`run-sandbox`), and from PowerShell 5.1+ (`run-sandbox.ps1`). The primary developer machine is Windows. Watch for CRLF line endings: add a `.gitattributes` that forces `eol=lf` for `*.sh`, `*.py`, `*.conf`, `*.txt`, `Dockerfile` and `sandbox/*`.
- **Naming:** images are `ci-sandbox` and `ci-sandbox-proxy`. Each run's Compose project is the first free name of `ci-sandbox`, `ci-sandbox-2`, ... ([0052](docs/decisions/0052-own-compose-project-per-concurrent-run.md)).
- **Jobs and mounting:** each job runs in a fresh container ([0038](docs/decisions/0038-fresh-container-per-job.md)), started by `bin/run-pipeline.py` on the host ([0039](docs/decisions/0039-host-side-orchestrator.md)). The host workspace is mounted read-only and copied to `/__w/1/s` (the ADO `Build.SourcesDirectory` layout); a run never changes it. Only each job's `/__w/1/a` comes back to the host ([0040](docs/decisions/0040-fresh-workspace-copy-per-job.md)).
- **No secrets** in the images, the allowlist, examples or tests.

## Things not to do

- Do not attach the sandbox container to any network with a route out. That rules out `--network host`, the default bridge, and the `egress` network.
- Do not add allowlist entries to make a test or example pass. Allowlist changes are a deliberate decision for the repository owner.
- Do not support wildcards beyond the leading-dot subdomain form, IP or CIDR entries, or ports other than 80 and 443, without updating this file first.
- Do not make the proxy decrypt TLS, or add a proxy CA certificate to the sandbox.
- Do not install packages or fetch anything in `sandbox/` scripts or `bin/run-pipeline.py`. User scripts may install software with sudo; the sandbox's own code must not.
- Do not remove passwordless sudo to "harden" the sandbox. The network boundary is the security boundary, and pipelines expect sudo to be there.
- Do not try to run the real ADO agent (`Agent.Listener`) in the sandbox. It needs a registered ADO organization.
- Do not silently ignore unsupported YAML. Fail with a message that names the unsupported key.
- Do not add support for ADO tasks, task shims, or non-bash step types, and do not add a flag that skips rejected steps. This is settled ([0012](docs/decisions/0012-bash-only-steps.md)).
- Do not expand templates or evaluate `${{ }}` expressions. Input must be fully built by ADO ([0011](docs/decisions/0011-fully-built-yaml-primary-input.md)).
