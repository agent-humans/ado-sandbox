# AGENTS.md

Guidance for AI coding agents (and humans) working in this repository.

## Purpose

This repository, **ci-sandbox**, builds a **network-restricted Docker sandbox** for testing CI pipeline work locally. The first supported format is Azure DevOps (ADO) pipelines.

The sandbox:

- Is a **Docker container**, defined by the `Dockerfile` in this repository, built on the **latest Ubuntu LTS** image.
- Has a **toolchain you customize in the Dockerfile**.
- Gives the step user **passwordless `sudo`**, as Microsoft-hosted agents do.
- Has **no outbound network access**, except to the hosts on an **allowlist kept in this repository**.
- Mimics an ADO Linux agent closely enough that scripts behave as they would on a real agent.
- **Primary goal:** runs a **fully built ADO YAML pipeline** (templates already expanded by ADO) end to end. It also runs a single **bash script** or a bare list of **YAML steps**.
- Runs **bash steps only**. Azure DevOps tasks are not supported.

It does **not** connect to Azure DevOps or register an agent. It is a local harness for checking that pipelines work before they are pushed.

## Documentation

`AGENTS.md` is the source of truth. The docs below explain and expand on it, and must not contradict it.

**Every session** ([0024](docs/decisions/0024-session-handoff-structure.md)):

1. **Start:** read [docs/progress.md](docs/progress.md) after this file, especially "Awaiting the repository owner", and the recent entries in [docs/failures.md](docs/failures.md). Claude Code shows the failures and any guard warnings when the session starts.
2. **Finish:** rewrite progress.md so it's true again (current state, environment, awaiting the owner, known issues, next steps). Append an entry to [docs/session-log.md](docs/session-log.md). The Stop hook blocks until progress.md is newer than every file you changed.

| Doc | Covers |
| --- | --- |
| [docs/progress.md](docs/progress.md) | The present: current state, environment, awaiting the owner, known issues, next steps |
| [docs/session-log.md](docs/session-log.md) | One entry per session: what was done and learned. **Append-only**, not loaded at start |
| [docs/architecture.md](docs/architecture.md) | Design, components, run flow, security model, key decisions, open questions |
| [docs/decisions/](docs/decisions/README.md) | Decision records: why each decision was made and what was rejected. **Proposed** records are drafts; decided records are **append-only** |
| [docs/failures.md](docs/failures.md) | Failed implementation attempts, one line each. **Append-only** |

**Failed implementation attempts are recorded** ([0021](docs/decisions/0021-failures-are-implementation-failures.md)). `docs/failures.md` is for failures to implement something, not for every failed command.

- **Automatic:** when a test run fails after an artifact it covers has changed (a failed green attempt), `.claude/hooks/failure-hook.sh` appends a line. Expected red runs, other failed commands, and hook blocks are not recorded.
- **By hand:** when you abandon an approach, revert an attempt, or can't meet a requirement, record it with `bash .claude/hooks/failure-hook.sh note "<requirement or test>" "<what was tried and why it failed>"`.
- Never edit or delete lines. When a failure teaches something, append an indented `- Lesson:` line under it. A failure that keeps coming back belongs in progress.md's known issues.
- Run tests directly, not piped into `grep` or `tail`, so their exit code reaches the hook.

**Decision records are explicitly Proposed or decided** ([0026](docs/decisions/0026-proposed-drafts-accepted-append-only.md)). Each record's status history ends in one explicit status: `Proposed`, `Accepted`, `Rejected`, `Deprecated` or `Superseded by NNNN`.

- **Proposed** means a draft. Its text may be revised, but only the repository owner moves it out of Proposed.
- **Accepted** (or any other decided status) means **append-only**, from the commit that records it. Never edit or delete the existing text. To change a decision, add a new record that supersedes it, and append the status change to the old record.
- Records are never deleted, and numbers are never reused. A dropped proposal becomes `Rejected`.

Any change to scope, requirements or design that settles a question needs a decision record. The rules are in [docs/decisions/README.md](docs/decisions/README.md).

**Every docs update starts here, in `AGENTS.md`, and then flows down through `docs/`.** Follow the [update-docs skill](.claude/skills/update-docs/SKILL.md) for any change to these files. When you add, rename or remove a doc, update the table above.

**This file has a hard limit of 500 lines** (`wc -l AGENTS.md`). Detail that would push it over the limit moves to a doc in `docs/`, and a short summary with a link stays here. The skill describes how.

**Enforcement.** `scripts/check-docs.sh` checks these rules:

- the line limit;
- renamed or removed terms coming back (listed in `scripts/docs-stale-terms.txt`);
- every doc registered in the table above;
- relative links resolve;
- decision record numbering, index, an explicit status, and append-only history once decided;
- `docs/progress.md` updated after **any** change in the repository: docs, code, tests or settings ([0023](docs/decisions/0023-guard-enforcement-and-prove-red.md)).

Claude Code runs it through hooks configured in `.claude/settings.json`, with the hook scripts in `.claude/hooks/` ([0027](docs/decisions/0027-hooks-in-claude-hooks.md)): after every `.md` edit, and before finishing a turn. `scripts/check-guards.sh` checks, before every finish and at every session start, that the hooks, the artifact list and the enforcement files are all still in place ([0023](docs/decisions/0023-guard-enforcement-and-prove-red.md)). **Never remove or weaken a guard, hook or check to get past it.** Another Stop hook shows you the estimated context window used and left ([0022](docs/decisions/0022-report-context-window-at-stop.md)). Other agents must run `scripts/check-docs.sh`, `scripts/check-tests.sh --all` and `scripts/check-guards.sh` themselves. When you rename or remove a term, add the old name to `scripts/docs-stale-terms.txt`. `CLAUDE.md` only imports this file and `docs/progress.md`; never put rules there.

## Working with the repository owner

- **Planning days stay planning.** When the owner says a session is for planning, change docs only: no artifacts, no builds.
- **Ask before anything outward-facing or hard to undo:** downloads, network access beyond what's already approved, pushing, and deleting or resetting history files.
- **The owner's questions are the owner's.** Never resolve an item in progress.md's "Awaiting the repository owner", an open question in `docs/architecture.md` §10, or a Proposed decision record. Add new ones to that list. If work has to build on a Proposed decision, say so, and record it in the session log.
- **Record decisions.** Any choice the owner makes about scope, design or process becomes a decision record, through the update-docs skill.
- **Answer questions directly and briefly.** Offer pages or extra work in one line, rather than producing them unasked.
- **Change repository files with the Edit and Write tools, not shell commands** (`sed -i`, redirects, scripts that write files). Shell writes skip the hooks that check each change. A shell write is allowed only as a repair the hooks can't allow, for example fixing a broken checker. Explain it in the session log.
- **Commit at the end of a change** once all checks pass, with the attribution trailer. Never push without being asked.

## Hard requirements

These are non-negotiable. Do not weaken them to make something easier.

1. **Docker is the sandbox.** The sandbox is a Docker image built from this repository's `Dockerfile`, plus the egress proxy described below, run with Docker Compose. Do not add other isolation layers (VMs, nested containers) or a second container runtime.
2. **Outbound access only to allowlisted hosts.** At runtime, the sandbox can reach only the hosts listed in [`network/allowlist.txt`](network/allowlist.txt). Everything else is blocked. When the allowlist is empty, the sandbox is fully offline. See [Network allowlist](#network-allowlist).
3. **Enforced by the network, not by convention.** The sandbox container must have no route to the internet. Its only way out is the egress proxy. Setting `HTTP_PROXY` alone is not enforcement, because any process can ignore it, and the step user has sudo.
4. **Latest Ubuntu LTS base.** Use `ubuntu:<current LTS>` (currently `ubuntu:26.04`) for both the sandbox and the proxy image. Pin the version tag, not `latest`, so builds are reproducible. Bump it on purpose when a new LTS ships.
5. **Three input modes**, all handled by one entry point and one runner:
   - **Primary:** a fully built pipeline: `run-sandbox pipeline ./path/to/pipeline.full.yml`
   - A bare list of steps: `run-sandbox steps ./path/to/steps.yml`
   - A bash script: `run-sandbox script ./path/to/script.sh [args...]`
6. **Bash steps only.** Only `bash:` and `script:` steps run, plus `checkout: self` and `checkout: none`. Every other step, including every `task:` (even `Bash@3` and `CmdLine@2`), `publish:`, `download:`, `pwsh:` and `powershell:`, is rejected before anything runs. There is no flag to skip rejected steps. ADO tasks will never be supported.
7. **Non-root user with passwordless sudo.** Steps run as an unprivileged user (for example `vsts`) that is configured with `NOPASSWD: ALL` in `/etc/sudoers.d/`, as on hosted agents. Steps must not run as root by default. The sandbox container must not use `--privileged` and must not get the `NET_ADMIN` or `NET_RAW` capabilities.
8. **Exit codes propagate.** A failing step fails the run with a non-zero exit code, matching ADO semantics.

## Network allowlist

### How it works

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

### The allowlist file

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

### Seeing what was blocked

The proxy logs each request it denies. When a run finishes, `run-sandbox` prints the unique blocked host names, for example `Blocked: registry.npmjs.org (3 requests)`, so users know what they might need to add. It never adds them automatically.

## Expected layout

The repository starts empty. Build toward this structure, and keep it updated here if it changes.

```text
.
├── AGENTS.md                 # Source of truth for scope and rules
├── CLAUDE.md                 # Imports AGENTS.md and docs/progress.md for Claude Code
├── README.md                 # User-facing quick start
├── .gitattributes            # LF line endings
├── .claude/
│   ├── settings.json         # Hook configuration: runs the scripts in .claude/hooks/
│   ├── hooks/                # Hook scripts (0027): docs-hook.sh, tests-hook.sh, failure-hook.sh, context-hook.sh
│   └── skills/
│       ├── update-docs/SKILL.md  # How docs are updated (AGENTS.md → docs/)
│       └── test-first/SKILL.md   # Write the failing test, then the artifact
├── scripts/
│   ├── check-docs.sh         # Enforces the docs rules
│   ├── check-tests.sh        # Refuses artifacts that no test covers
│   ├── check-guards.sh       # Fails if hooks, artifact list or enforcement files are missing
│   ├── check-red.sh          # Proves each test fails without its artifacts
│   ├── doctor.sh             # Reports which tools are available
│   └── docs-stale-terms.txt  # Renamed or removed terms that must not return
├── docs/
│   ├── progress.md           # Session handoff: the present only
│   ├── session-log.md        # Append-only history, one entry per session
│   ├── failures.md           # Append-only failure log, written by failure-hook.sh
│   ├── architecture.md       # Design and decisions summary
│   └── decisions/            # Decision records (NNNN-slug.md): Proposed drafts, append-only once decided
├── Dockerfile                # Sandbox image; toolchain is customized here
├── compose.yaml              # sandbox + proxy services, internal + egress networks
├── network/
│   └── allowlist.txt         # Outbound allowlist (source of truth)
├── proxy/
│   ├── Dockerfile            # Ubuntu LTS + Squid
│   └── squid.conf            # Reads allowlist.txt; denies everything else
├── sandbox/
│   ├── entrypoint.sh         # Dispatches to pipeline, steps or script mode
│   ├── run-pipeline.py       # Validates, plans and runs stages, jobs and steps
│   └── ado-env.sh            # Sets ADO predefined variables
├── bin/
│   ├── run-sandbox           # Host wrapper (bash): builds, starts the proxy, runs the sandbox
│   └── run-sandbox.ps1       # Host wrapper for Windows/PowerShell
├── examples/
│   ├── hello.sh
│   ├── steps.yml
│   └── pipelines/            # Real fully built pipelines (secrets removed); acceptance tests
├── package.json              # pnpm devDependencies: bats, bats-support, bats-assert, bats-file
├── pnpm-lock.yaml            # Pins the exact bats versions (node_modules/ is git-ignored)
└── tests/                    # bats-core tests, written BEFORE their artifacts (Test first)
    ├── run-all.sh            # Runs every *-test.bats (--fast skips docker-tagged tests)
    ├── helpers/              # common.bash (libraries, require_docker, make_repo), docs.bash
    ├── artifact-paths.txt    # Which paths are artifacts and need a covering test
    ├── *-test.bats           # Tooling: check-tests, check-docs, docs-hook, failure-hook,
    │                         #   context-hook, guards, check-red, doctor
    ├── network-test.bats     # Allowlisted host reachable; everything else blocked
    ├── sudo-test.bats        # Non-root user with working passwordless sudo
    ├── runner-test.bats      # run-pipeline.py through its CLI, including --plan
    ├── pipeline-test.bats    # Examples and pipelines end to end; exit codes and output
    └── fixtures/             # Test inputs: offline .deb, pipelines with expected results
```

## Test first

**Every requirement gets a failing test before the artifact that meets it exists.** Follow the [test-first skill](.claude/skills/test-first/SKILL.md) for any change that adds or changes behavior. The decision is [0016](docs/decisions/0016-test-first.md).

1. **Test:** write a test for the requirement, citing its source (a hard requirement here, a section of `docs/architecture.md`, or a decision record).
2. **Red:** run it and see it fail, for the reason you expect.
3. **Artifact:** write the smallest artifact that makes it pass: Dockerfile, Compose file, proxy config, script or runner code.
4. **Green:** run it and see it pass. Then run the whole suite.

Never weaken, skip or delete a test to make an artifact pass. A bug fix starts with a test that reproduces the bug. If you can't run a test (for example, there's no Docker), say so: the change is not verified.

**Tests are written in bats-core** ([0019](docs/decisions/0019-bats-core-for-tests.md), installed with pnpm per [0025](docs/decisions/0025-install-bats-with-pnpm.md)):

- Files are named `<name>-test.bats`, for example `tests/network-test.bats`. No other names count as tests.
- Test names are requirement sentences: `@test "a host not on the allowlist is blocked"`.
- Assertions use the bats-assert and bats-file libraries, loaded through `tests/helpers/common.bash`.
- bats-core and its libraries are pnpm `devDependencies` in `package.json`, pinned by `pnpm-lock.yaml`. pnpm itself is pinned by the `packageManager` field and enabled with `corepack enable`. Install once with `pnpm install --frozen-lockfile` (it downloads from the npm registry), then run everything with `tests/run-all.sh`. Don't vendor bats or install it any other way.
- **Transition:** until the move to pnpm is built (test first), the tests still run from the old `vendor/bats/` copy, which is then deleted.
- Tests that need Docker are tagged `docker` and call `require_docker`. When they're skipped, the change is unverified. The only other allowed skip is `require_windows`, for Windows path handling.
- **Prove the test can fail:** `bash scripts/check-red.sh tests/<name>-test.bats` deletes the covered artifacts in a throwaway copy, and requires the test to fail ([0023](docs/decisions/0023-guard-enforcement-and-prove-red.md)).

Details are in [docs/architecture.md §4.5](docs/architecture.md#45-test-suite-tests-bats-core).


**Enforcement** ([0019](docs/decisions/0019-bats-core-for-tests.md)):

- Paths listed in `tests/artifact-paths.txt` are artifacts.
- A test declares what it covers with a `# Covers: <glob>` line, in a `tests/**/<name>-test.bats` file outside `tests/fixtures/`.
- `scripts/check-tests.sh` refuses any artifact that no test covers. Claude Code runs it through hooks: before every Edit or Write, which blocks the write, and before finishing, which scans every artifact. If the checker itself crashes, writes go through with a warning so it can be repaired, but finishing stays blocked.
- Removing a line from `tests/artifact-paths.txt`, or a `Covers:` line from a test, weakens enforcement. Treat it like deleting a test.

## Pipeline support

`run-pipeline.py` runs all three modes. `steps` and `script` input becomes a pipeline with one stage and one job.

The runner:

- **Validates before running anything.**
  - It rejects input that isn't fully built (`template:`, `extends:`, or `${{` anywhere), and explains how to download the full YAML.
  - It rejects unsupported keys and every non-bash step, listing **all** offenders with their stage, job and display name.
  - It prints the plan: the stages, jobs and steps.
- **Runs stages and jobs one at a time,** in `dependsOn` order. `strategy: matrix` and `parallel` are expanded and run in sequence. `deployment:` jobs run with the `runOnce` strategy.
- **Handles conditions** at stage, job and step level, with `succeeded()`, `failed()`, `succeededOrFailed()`, `always()`, `eq`/`ne`/`and`/`or`/`not`, `variables[...]`, `dependencies.*` and `stageDependencies.*`.
- **Honors step properties:** `displayName`, `env`, `workingDirectory`, `condition`, `continueOnError`, `enabled`, `timeoutInMinutes`. Each step runs as a temporary script with `bash --noprofile --norc -e -o pipefail`.
- **Resolves variables:**
  - ADO predefined variables (`TF_BUILD=True`, `AGENT_*`, `BUILD_*`, `SYSTEM_*`);
  - `variables:` at pipeline, stage and job level;
  - values given with `--var` and `--var-file`, which replace variable groups and secrets;
  - output variables passed between jobs and stages.

  It expands `$(var)` in step bodies before running them.
- **Parses logging commands:** `##vso[task.setvariable]` (including `isOutput=true`), `##vso[task.logissue]` and `##vso[task.complete]`. It prints `##[group]`, `##[error]` and `##[warning]` readably.
- **Ignores** `pool`, `trigger`, `pr`, `schedules` and `resources.pipelines`, with an info line in the plan. It **rejects** `container:` jobs, `services:`, variable `group:` entries without a local value, and checkouts of other repositories.
- **Reports** a summary table (stage → job → result and duration). The exit code is 0 only when the result is `Succeeded` or `SucceededWithIssues`.

Details, including job isolation and the full feature table: [docs/architecture.md §4.3](docs/architecture.md#43-entry-point-and-pipeline-runner-sandbox).

## Toolchain customization

The `Dockerfile` is the single place where the toolchain is defined. Users customize the sandbox by changing it, so keep it easy to read and edit. The image build has normal network access. The allowlist applies only at runtime.

**Base layer (always installed).** This is what the sandbox itself needs, plus what most pipelines expect:

- `bash`, `coreutils`, `sudo`, `git`, `jq`, `curl`, `wget`, `unzip`, `zip`, `ca-certificates`, `python3` with `pyyaml`

**Optional tools, behind build args.** Each one is off by default, and is enabled like this:

```bash
docker build --build-arg INSTALL_PWSH=true --build-arg INSTALL_NODE=true -t ci-sandbox .
```

| Build arg | Installs |
| --- | --- |
| `INSTALL_PWSH` | PowerShell 7 (`pwsh`) |
| `INSTALL_AZCLI` | Azure CLI |
| `INSTALL_NODE` | Node.js LTS (`NODE_VERSION` picks the major version) |
| `INSTALL_DOTNET` | .NET SDK (`DOTNET_VERSION` picks the version) |
| `EXTRA_APT_PACKAGES` | A space-separated list of extra apt packages |

**User section.** The Dockerfile ends with a clearly marked block where users add their own tools:

```dockerfile
# ---- Custom toolchain: add your own tools below this line ----
```

Keep it after the base and optional layers, so editing it doesn't invalidate the cached layers above.

**Derived images.** It must also work to customize without editing this repository, by starting another Dockerfile with `FROM ci-sandbox`. `run-sandbox` takes an `--image <name>` option to run such an image, still behind the proxy.

Rules for Dockerfile changes:

- Every new tool goes in through a build arg or the user section, never through a runtime install in `entrypoint.sh` or `run-pipeline.py`.
- Each optional layer cleans the apt lists (`rm -rf /var/lib/apt/lists/*`) in the same `RUN` command.
- Document each new build arg in the table above and in the README.

## Installing software at runtime with sudo

Because the step user has passwordless sudo, scripts can install software during a run, from either of these sources:

- **Allowlisted hosts.** For example, uncomment `archive.ubuntu.com` and `security.ubuntu.com` in the allowlist, and `sudo apt-get update && sudo apt-get install <pkg>` works through the proxy.
- **Local files.** `run-sandbox` takes a `--packages <dir>` option that mounts a host directory read-only at `/packages`. Scripts can then use `sudo dpkg -i /packages/foo.deb`, or `pip install --no-index --find-links /packages ...`.

Software installed at runtime lasts only for that container run. Each run starts from a clean image. Within a run, all jobs share one container, so software installed in one job is still there in later jobs. For tools that every run needs, add them to the Dockerfile instead.

## Conventions

- **Shell scripts:** `#!/usr/bin/env bash` with `set -euo pipefail`. Must pass `shellcheck`.
- **Python:** standard library plus `pyyaml` only. Python 3.12+ type hints.
- **Tests:** bats-core only, installed with pnpm ([0019](docs/decisions/0019-bats-core-for-tests.md), [0025](docs/decisions/0025-install-bats-with-pnpm.md)). No Python test frameworks.
- **Host wrappers** must work from Git Bash, WSL, Linux and macOS (`run-sandbox`), and from PowerShell 5.1+ (`run-sandbox.ps1`). The primary developer machine is Windows. Watch for CRLF line endings: add a `.gitattributes` that forces `eol=lf` for `*.sh`, `*.py`, `*.conf`, `*.txt`, `Dockerfile` and `sandbox/*`.
- **Naming:** images are `ci-sandbox` and `ci-sandbox-proxy`. The Compose project name is `ci-sandbox`.
- **Mounting:** the host workspace mounts at `/__w/1/s` (the ADO `Build.SourcesDirectory` layout), read-write. Artifacts go under `/__w/1/a`.
- **No secrets** in the images, the allowlist, examples or tests.

## Verifying changes

Before you call a change done (every test here was written before its artifact; see [Test first](#test-first)):

1. `docker compose build` succeeds for both the sandbox and the proxy.
2. `tests/network-test.bats` passes. It runs with a test allowlist that contains one known host. Inside the sandbox:
   - `curl https://<allowlisted host>` succeeds.
   - `curl https://<host not on the list>` fails with a proxy denial.
   - `curl --noproxy '*' https://<allowlisted host>` fails, because there is no direct route.
   - `curl https://<IP address>` fails, even when that address belongs to an allowlisted host.
   - `curl` to an allowlisted host on a port other than 80 or 443 fails.
   - As root, through `sudo`, unsetting the proxy variables still gets no direct access.
   - With an empty allowlist, every outbound request fails.
3. `tests/sudo-test.bats` passes. The step user isn't root (`id -u` is not 0), `sudo -n true` succeeds, and `sudo dpkg -i` can install a small local `.deb` test fixture.
4. Building with each optional build arg set to `true` still succeeds. For a quick check, at least build with all of them enabled at once.
5. `tests/pipeline-test.bats` and `tests/runner-test.bats` pass. Every example and every pipeline in `examples/pipelines/` produces the expected exit code and output. The tests include a deliberately failing step, and a pipeline with a `task:` step that must be rejected before anything runs.
6. `shellcheck` passes on all shell scripts.
7. `scripts/check-docs.sh` passes.
8. `scripts/check-tests.sh --all` and `scripts/check-guards.sh` pass, and `tests/run-all.sh` passes with no `docker` tests skipped.
9. `scripts/check-red.sh --all` passes: every test fails without its artifacts.

If you cannot run Docker in your environment, say so explicitly. Do not claim the change is verified.

## Things not to do

- Do not attach the sandbox container to any network with a route out. That rules out `--network host`, the default bridge, and the `egress` network.
- Do not add allowlist entries to make a test or example pass. Allowlist changes are a deliberate decision for the repository owner.
- Do not support wildcards beyond the leading-dot subdomain form, IP or CIDR entries, or ports other than 80 and 443, without updating this file first.
- Do not make the proxy decrypt TLS, or add a proxy CA certificate to the sandbox.
- Do not install packages or fetch anything in `entrypoint.sh` or `run-pipeline.py`. User scripts may install software with sudo; the sandbox's own code must not.
- Do not remove passwordless sudo to "harden" the sandbox. The network boundary is the security boundary, and pipelines expect sudo to be there.
- Do not try to run the real ADO agent (`Agent.Listener`) in the sandbox. It needs a registered ADO organization.
- Do not silently ignore unsupported YAML. Fail with a message that names the unsupported key.
- Do not add support for ADO tasks, task shims, or non-bash step types, and do not add a flag that skips rejected steps. This is settled ([0012](docs/decisions/0012-bash-only-steps.md)).
- Do not expand templates or evaluate `${{ }}` expressions. Input must be fully built by ADO ([0011](docs/decisions/0011-fully-built-yaml-primary-input.md)).
