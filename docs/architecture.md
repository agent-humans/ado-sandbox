# ci-sandbox architecture

**Status:** Draft, for planning. Nothing described here is built yet.
**Last updated:** 2026-12-05

This document describes how ci-sandbox is designed and why. For the rules that coding agents must follow while building it, see [AGENTS.md](../AGENTS.md). `AGENTS.md` is the source of truth: if the two disagree, `AGENTS.md` wins, and this document is corrected to match. Changes follow the [update-docs skill](../.claude/skills/update-docs/SKILL.md). The reasoning behind each decision is in [decisions/](decisions/README.md).

## 1. Problem

Pipeline steps are usually tested by pushing a commit and waiting for a CI run. That's slow, and it also hides two kinds of problem until late:

- **Hidden network dependencies.** A step quietly downloads a tool, calls an API or pulls a package that the pipeline never declared.
- **Environment differences.** A script works on a developer machine but fails on the agent, because of a different OS, user, paths or variables.

ci-sandbox runs pipelines locally in a container that looks like a CI agent. Its network access is limited to an explicit, reviewed allowlist.

## 2. Goals and non-goals

### Primary goal: run a fully built pipeline

**The main purpose of ci-sandbox is to take a fully built ADO YAML pipeline and run it end to end, locally.**

"Fully built" means the final, expanded YAML that Azure DevOps produces before it runs a pipeline:

- Templates and `extends` have been inlined.
- Template expressions (`${{ }}`) and runtime parameters have been resolved.
- The result is one self-contained document with `stages`, `jobs` and `steps`.

You can get this YAML from either of these places:

- **The ADO pipeline editor:** the "Download full YAML" menu item.
- **The ADO REST API:** a preview run (`POST .../pipelines/{id}/preview`, or `runs` with `previewRun: true`) returns it as `finalYaml`.

Because ADO has already done the expansion, ci-sandbox doesn't need to reimplement template expansion or expression evaluation. It runs what ADO would run. All other features in this document are designed to serve this goal.

```bash
run-sandbox pipeline ./build/pipeline.full.yml
```

### Goals

- **Primary:** run a **fully built ADO YAML pipeline** (stages, jobs and steps) locally with one command. See [§4.3](#43-entry-point-and-pipeline-runner-sandbox).
- **Secondary:** run a single **bash script**, or a bare **list of YAML steps**, for quick checks. Internally these are treated as a pipeline with one job.
- Look enough like a Microsoft-hosted Ubuntu agent that results carry over: Ubuntu LTS, a non-root user with sudo, ADO variables, the ADO directory layout, and `##vso` logging commands.
- **Deny outbound network access by default.** Allow it only to hosts listed in a file in this repository.
- Make the **toolchain easy to customize** through the Dockerfile.
- Work on a **Windows developer machine** with Docker Desktop, as well as on Linux and macOS.

### Non-goals

- Running the real Azure DevOps agent or connecting to an ADO organization.
- **Expanding pipelines.** ci-sandbox does not inline templates or evaluate `${{ }}` expressions. If the input still has `template:`, `extends:` or `${{`, it fails and explains how to get the fully built YAML.
- **Azure DevOps tasks.** Built-in and marketplace tasks (`task:` steps, and shortcuts that run them, such as `publish:` and `download:`) are not supported and never will be. Every step must be a bash script. A pipeline that contains a task is rejected before anything runs.
- **Other script types.** `pwsh:` and `powershell:` steps are not supported. Bash only.
- **Parallel execution and multiple agents.** Jobs run one at a time, in dependency order.
- Acting as a hardened security boundary against a determined attacker (see [§7 Security model](#7-security-model)).
- Replacing CI. The sandbox is for fast feedback before pushing.

## 3. System overview

```text
 Host (Windows / Linux / macOS)
 ┌──────────────────────────────────────────────────────────────────┐
 │  bin/run-sandbox(.ps1) ── docker compose run ──▶ Docker          │
 │                                                                  │
 │  ┌─ sandbox-internal (internal: true) ─┐                         │
 │  │                                     │                         │
 │  │  ┌─────────────┐     ┌───────────┐  │     egress (bridge)     │
 │  │  │  sandbox    │────▶│   proxy   │──┼─────────────────────────┼──▶ allowlisted
 │  │  │  user: vsts │HTTP │  (Squid)  │  │                         │    hosts only
 │  │  │  (sudo)     │proxy│           │  │                         │
 │  │  └──────▲──────┘     └─────▲─────┘  │                         │
 │  └─────────┼──────────────────┼────────┘                         │
 │            │ bind mounts      │ read-only mount                  │
 │   workspace → /__w/1/s        network/allowlist.txt              │
 │   --packages → /packages (ro)                                    │
 └──────────────────────────────────────────────────────────────────┘
```

The design has two containers and two networks:

| Piece | Attached to | Role |
| --- | --- | --- |
| `sandbox` container | `sandbox-internal` only | Runs the user's script or steps as `vsts` |
| `proxy` container | `sandbox-internal` and `egress` | The only way out. Forwards requests to allowlisted hosts and refuses everything else |
| `sandbox-internal` network | — | Created with `internal: true`, so Docker gives it no gateway and no route out |
| `egress` network | — | A normal bridge network. Only the proxy uses it |

## 4. Components

### 4.1 Sandbox image (`Dockerfile`)

- Base: `ubuntu:26.04`, pinned.
- Layers, in order, for good build caching:
  1. **Base packages:** bash, sudo, git, jq, curl, wget, zip, unzip, ca-certificates, python3, pyyaml.
  2. **Agent user:** `vsts`, with `NOPASSWD: ALL` in `/etc/sudoers.d/vsts`.
  3. **Optional tools,** each behind a build arg: `INSTALL_PWSH`, `INSTALL_AZCLI`, `INSTALL_NODE`, `INSTALL_DOTNET`, `EXTRA_APT_PACKAGES`.
  4. **Proxy settings:**
     - The `HTTP_PROXY`, `HTTPS_PROXY` and `NO_PROXY` variables, in both upper and lower case.
     - `/etc/apt/apt.conf.d/99proxy`.
     - The system gitconfig `http.proxy`.
     - `sudo` keeps the proxy variables (`Defaults env_keep`).
  5. **Sandbox scripts** from `sandbox/`.
  6. **Custom toolchain:** a user-editable section at the end.
- Entry point: `sandbox/entrypoint.sh`.

The build has normal network access. The allowlist only applies to runs.

### 4.2 Proxy image (`proxy/Dockerfile`, `proxy/squid.conf`)

- Base: the same pinned `ubuntu:26.04`, plus the `squid` package.
- The policy in `squid.conf`, in summary:
  - Allow only `CONNECT` to port 443 and plain HTTP to port 80.
  - Allow only destinations matching `dstdomain` entries from `/etc/squid/allowlist.txt`, which is mounted from `network/allowlist.txt`.
  - Deny requests to IP literals.
  - `http_access deny all` at the end.
  - No TLS decryption (`ssl_bump`).
- The access log is written where `run-sandbox` can read it, so it can report blocked hosts after a run.
- Squid needs a syntax translation: a line `.example.com` in our file means "example.com and its subdomains", which Squid's `dstdomain` already supports. A small startup script checks the file and rejects unsupported entries before Squid starts.

### 4.3 Entry point and pipeline runner (`sandbox/`)

| File | Responsibility |
| --- | --- |
| `entrypoint.sh` | Parses the mode (`pipeline`, `steps` or `script`), sources `ado-env.sh`, switches to `vsts`, and runs the work |
| `ado-env.sh` | Exports ADO predefined variables: `TF_BUILD`, `AGENT_*`, `BUILD_*`, `SYSTEM_*` |
| `run-pipeline.py` | Loads a fully built pipeline, validates it, plans the stages and jobs, and runs them |

All three modes go through the same runner:

| Mode | Input | Becomes |
| --- | --- | --- |
| `pipeline` | Fully built YAML with `stages`, `jobs` or `steps` | Used as is |
| `steps` | A bare step list, or a document with `steps:` | One stage with one job |
| `script` | A bash script and its arguments | One stage with one job and one `bash` step |

#### Run phases

1. **Validate.**
   - Reject input that isn't fully built (`template:`, `extends:`, or `${{` anywhere), with a message explaining how to download the full YAML.
   - Reject unsupported keys, and name them.
   - Reject any step that isn't a bash step (see [Steps: bash only](#steps-bash-only)). List **every** offending step with its stage, job and display name, not just the first one, so users can fix them all at once.
   - Before anything runs, print a plan: the stages, jobs and steps. With `--plan`, the runner stops here and runs nothing. Tests use this to check validation and planning without Docker.
2. **Plan.** Sort stages by `dependsOn`, then sort jobs within each stage the same way. Expand `strategy: matrix` into one job per matrix entry. Expand `parallel` into copies of the job. All of these run one after another.
3. **Run each job.** For each job:
   - Evaluate the job's `condition` against the results of the jobs it depends on.
   - Reset the job's directories (`/__w/1/a`, `/__w/1/b`, `/__w/_temp`), as a fresh hosted agent would have.
   - Resolve variables, in this order: predefined variables, pipeline `variables:`, stage `variables:`, job `variables:`, output variables from dependencies, then variables set by earlier steps.
   - Run the steps (see below).
4. **Report.** Print a summary table (stage → job → result and duration) and set the exit code: 0 only if the pipeline result is `Succeeded` or `SucceededWithIssues`. (`SucceededWithIssues` comes from `continueOnError` or `##vso[task.complete result=SucceededWithIssues]`.)

#### Running a step

- Check `enabled` and `condition`.
- Expand `$(var)` in the step's body.
- Write the body to a temporary script and run it with `bash --noprofile --norc -e -o pipefail`, applying `env`, `workingDirectory` and `timeoutInMinutes`.
- Watch output as it streams, line by line, for `##vso[...]` and `##[...]` commands.
- Apply `continueOnError`, and record the step result.

#### Steps: bash only

ci-sandbox runs exactly one kind of step: a bash script.

| Step | Handling |
| --- | --- |
| `bash:` | Runs with bash |
| `script:` | Runs with bash, as ADO does on Linux agents |
| `checkout: self` / `checkout: none` | Not a script, but accepted because full YAML almost always contains one. `self` uses the mounted workspace; `none` skips it. Any other repository is rejected |
| `task:` | **Rejected.** Includes `Bash@3` and `CmdLine@2`: rewrite them as `bash:` steps |
| `publish:`, `download:`, `getPackage:`, `template:` | **Rejected.** `publish:` and `download:` are task shortcuts |
| `pwsh:`, `powershell:` | **Rejected** |

A rejected step fails validation, so nothing runs. There is no flag to skip unsupported steps. Silently skipping steps would make a local pass mean nothing.

Jobs share files through the workspace (`/__w/1/s`), which stays the same for the whole run. Pipeline artifacts are therefore not needed locally.

#### Supported pipeline features

| Feature | Support |
| --- | --- |
| `stages`, `jobs`, `steps`, `dependsOn`, `condition` | Supported. Conditions support `succeeded()`, `failed()`, `succeededOrFailed()`, `always()`, `eq`/`ne`/`and`/`or`/`not`, and `variables[...]`/`dependencies.*`/`stageDependencies.*` |
| `job:` | Supported |
| `deployment:` | Supported with the `runOnce` strategy. Only `deploy` and its pre- and post-hooks run. The environment is recorded but not contacted |
| `strategy: matrix`, `parallel` | Expanded and run one after another |
| `variables` at pipeline, stage and job level | Supported. A variable `group:` fails, unless it's provided locally with `--var` or `--var-file` |
| Output variables (`isOutput=true`) | Supported across jobs and stages through `dependencies.*` and `stageDependencies.*` |
| Steps | `bash:` and `script:` only. See above |
| `pool`, `trigger`, `pr`, `schedules`, `resources.pipelines`, `lockBehavior` | Ignored, with an info line in the plan |
| `container:` jobs, `services:` | Fail clearly. Possible later (see §10) |
| `template:`, `extends:`, `${{ }}` | Fail: the input isn't fully built |

#### Runner rules (binding, moved from AGENTS.md by decision 0028)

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

### 4.4 Host wrapper (`bin/run-sandbox`, `bin/run-sandbox.ps1`)

This is the only command users need. It:

1. Builds the images if they are missing or out of date.
2. Starts the proxy, and restarts it if `allowlist.txt` changed since the last run.
3. Runs the sandbox with `docker compose run --rm`, passing the mode, the input file and the mounts.
4. Reads the proxy's denied requests for this run and prints a summary.
5. Exits with the sandbox's exit code.

The Bash and PowerShell versions must behave the same. Keep most of the logic in Compose and in the container, so the two wrappers stay thin.

### 4.5 Test suite (`tests/`, bats-core)

Every test is written in [bats-core](https://github.com/bats-core/bats-core), the Bash Automated Testing System ([decision 0019](decisions/0019-bats-core-for-tests.md)). Tests are written **before** the artifacts they cover ([decision 0016](decisions/0016-test-first.md)), and hooks refuse any artifact without a covering test (§8).

bats-core and its libraries are pnpm `devDependencies` from their GitHub release tags, pinned to commits by `pnpm-lock.yaml`, with pnpm pinned by `packageManager`, without corepack ([decision 0034](decisions/0034-install-bats-from-github-tags.md)). None of them come from the npm registry: npm's `bats` is older, and npm's `bats-file` is a security placeholder.

```text
package.json                  devDependencies; packageManager pins pnpm
pnpm-lock.yaml                exact versions
node_modules/                 git-ignored; created by pnpm install --frozen-lockfile
├── bats/                     the runner (bin/bats)
├── bats-support/             output helpers that bats-assert needs
├── bats-assert/              assert_success, assert_failure, assert_output, ...
└── bats-file/                assert_file_exists, ...
tests/
├── run-all.sh                runs every tests/**/*-test.bats
├── helpers/common.bash       loads the libraries; shared helpers
├── fixtures/                 inputs and expected results (not tests)
├── check-tests-test.bats     enforcement scripts and hooks
├── network-test.bats         the network boundary (§7 invariants)
├── sudo-test.bats            user, sudo, capabilities
├── runner-test.bats          run-pipeline.py through its CLI and --plan
└── pipeline-test.bats        examples/pipelines end to end
```

`node_modules/` sits outside `tests/`, so `run-all.sh` never picks up the libraries' own test files.

**What a test looks like:**

```bash
#!/usr/bin/env bats
# Requirement: AGENTS.md hard requirement 2; decision 0005
# Covers: proxy/* compose.yaml

setup() {
  load helpers/common
  require_docker
}

# bats test_tags=docker,network
@test "a host not on the allowlist is blocked" {
  run_in_sandbox curl -sS https://example.org
  assert_failure
  assert_output --partial "403"
}

# bats test_tags=docker,network
@test "skipping the proxy gets no route out" {
  run_in_sandbox curl -sS --noproxy '*' https://allowed.test
  assert_failure
}
```

**Conventions:**

| Topic | Rule |
| --- | --- |
| File names | `<name>-test.bats` under `tests/`, outside `tests/fixtures/`. No other names count |
| Test names | A requirement sentence that must be true: `@test "a task step is rejected before any step runs"` |
| Traceability | Each file starts with a `# Requirement:` comment naming its source, and a `# Covers:` line listing the artifact globs it covers |
| Assertions | bats-assert and bats-file. No hand-written `[ ... ]` checks where an assertion exists, because assertions print what they expected and what they got |
| Helpers | `tests/helpers/common.bash`: `require_docker`, `require_windows`, `make_repo <paths>` (a throwaway copy of repository files), `win_path`, `fixture <name>`. Planned with the sandbox: `run_in_sandbox <cmd>` and `run_sandbox <mode> <file>` (the host wrapper) |
| Tags | `docker` for tests that need Docker, plus area tags (`network`, `sudo`, `runner`, `pipeline`). `tests/run-all.sh --fast` runs `--filter-tags '!docker'` for a quick loop |
| Skips | Only `require_docker` (and `require_windows`, for Windows path checks) may skip, and it prints why. A skipped test is unverified, never passed |
| Red proof | `scripts/check-red.sh <test>` or `--all` deletes the covered artifacts in a throwaway copy and requires each test to fail, which catches vacuous tests ([decision 0023](decisions/0023-guard-enforcement-and-prove-red.md)) |
| Isolation | Each test creates what it needs in `$BATS_TEST_TMPDIR` and starts from a clean sandbox container. Tests don't depend on each other's order |
| Output | The default pretty output locally; `--formatter junit` once CI exists |

**Where tests run.** On the host, in Bash (Git Bash on Windows), driving `docker compose` and `bin/run-sandbox`. The bats libraries come from `node_modules/`, so the host needs Bash, Docker, Python 3 (for `--plan` runs), and Node.js with pnpm. The suite itself needs no network access, apart from building the images and the first `pnpm install`. The network tests use a test allowlist with one known host.

**Testing the runner.** There are no Python unit tests. `runner-test.bats` calls `run-pipeline.py --plan` on fixture pipelines and checks:

- which inputs are rejected, and the messages that name every offending step;
- the planned order of stages and jobs (`dependsOn`, matrix);
- conditions, and variable resolution.

`pipeline-test.bats` runs the real thing end to end in the sandbox.

## 5. Run flow

Example: `run-sandbox pipeline build/pipeline.full.yml`

```text
 user        run-sandbox        docker compose        proxy            sandbox
  │ pipeline.yml  │                    │                 │                 │
  │──────────────▶│  build if needed   │                 │                 │
  │               │───────────────────▶│                 │                 │
  │               │  up -d proxy       │                 │                 │
  │               │───────────────────▶│────────────────▶│ load allowlist  │
  │               │  run --rm sandbox  │                 │                 │
  │               │───────────────────▶│──────────────────────────────────▶│ entrypoint.sh
  │               │                    │                 │                 │ run-pipeline.py
  │               │                    │                 │                 │ validate + plan
  │               │                    │                 │                 │ stage A / job 1
  │               │                    │                 │◀── CONNECT ─────│  step: curl ...
  │               │                    │                 │── allow/deny ──▶│
  │               │                    │                 │                 │ stage B / job 2 ...
  │               │                    │                 │                 │ summary table
  │               │◀─────────────────────────────── exit code ─────────────│
  │               │  read denied log   │                 │                 │
  │               │───────────────────────────────────────▶                │
  │◀──────────────│  output, blocked-host summary, exit code               │
```

## 6. Filesystem layout inside the sandbox

Paths follow a hosted ADO agent's `_work` layout, so scripts that use ADO variables find what they expect.

| Path | Variable | Source |
| --- | --- | --- |
| `/__w/1/s` | `BUILD_SOURCESDIRECTORY`, `SYSTEM_DEFAULTWORKINGDIRECTORY` | Host workspace, bind mount, read-write |
| `/__w/1/a` | `BUILD_ARTIFACTSTAGINGDIRECTORY` | Container-local. Optionally mounted with `--artifacts <dir>` |
| `/__w/1/b` | `BUILD_BINARIESDIRECTORY` | Container-local |
| `/__w/_temp` | `AGENT_TEMPDIRECTORY` | Container-local |
| `/packages` | — | `--packages <dir>`, read-only, optional |

Each run starts from a clean container, removed afterwards with `--rm`. Only the bind-mounted directories keep changes. Within a run, all jobs share one container. The per-job directories are reset between jobs, but software installed with `sudo` stays for later jobs. On hosted agents, every job starts on a fresh machine (see §10).

## 7. Security model

### What it protects against

- **Accidental network dependencies.** Steps that reach unlisted hosts fail loudly, and the blocked host appears in the summary.
- **Casual exfiltration.** Code in a step can't send data to arbitrary hosts.
- **Proxy bypass from inside.** The step user has sudo, so it can become root inside the container. Root still has:
  - no route out, because the internal network has no gateway,
  - no external DNS,
  - no `NET_ADMIN` capability, so it can't change routes or interfaces.

### What it does not protect against

- **Exfiltration to allowlisted hosts.** Allowing `github.com` also allows pushing data to any repository there. Every entry is a trust decision, and the allowlist should stay as small as possible.
- **Domain fronting.** The proxy checks the host name in `CONNECT`, not inside the TLS stream. A client can name an allowlisted CDN host in `CONNECT` and then ask that CDN for a different site. Mitigation is listed as an open question below.
- **Container escape.** Kernel or Docker vulnerabilities are out of scope. Use a trusted runtime and keep Docker updated.
- **Host-mounted data.** The workspace is mounted read-write, so a step can change or delete files in it.
- **Resource exhaustion.** There are no CPU, memory or disk limits yet. See the open questions.

### Invariants

These must stay true. Each one has a test in `tests/network-test.bats`.

1. The sandbox container is attached to no network except `sandbox-internal`.
2. The sandbox container has no added capabilities, is not privileged, and does not get the Docker socket.
3. The proxy denies by default. An empty allowlist means no outbound traffic.
4. The proxy never connects to IP literals or to ports other than 80 and 443.

## 8. Configuration

| What | Where | Who changes it |
| --- | --- | --- |
| Toolchain | `Dockerfile` build args and the custom section | Users, through PRs |
| Outbound hosts | `network/allowlist.txt` | Repository owner, through reviewed PRs |
| Proxy policy | `proxy/squid.conf` | Maintainers only. Changes must update this document |
| Image to run | `run-sandbox --image <name>` | Users, per run |
| Offline packages | `run-sandbox --packages <dir>` | Users, per run |
| Context window shown at the end of each turn | `CI_SANDBOX_CONTEXT_WINDOW` (tokens) overrides the assumed window | Users, per environment ([0022](decisions/0022-report-context-window-at-stop.md)) |
| Failure log | `docs/failures.md`: failed implementation attempts, recorded by `.claude/hooks/failure-hook.sh` (failed green test runs) or by agents (`note`) | Hooks and agents append; agents add `Lesson:` lines; nobody edits ([0021](decisions/0021-failures-are-implementation-failures.md)) |
| Lint and format rules | `biome.json`, checked by `scripts/check-lint.sh` (`pnpm lint`) | Maintainers, through PRs ([0030](decisions/0030-lint-and-format-with-biome.md)) |
| Variable groups and secrets | `run-sandbox --var NAME=value`, `--var-file <file>` | Users, per run. Never committed |

## 9. Key decisions

Each decision has a full record (context, alternatives, consequences) in [decisions/](decisions/README.md). Decided records are append-only, Proposed records are drafts ([decision 0026](decisions/0026-proposed-drafts-accepted-append-only.md)), and the records are the authority on why. This table is only a summary.

| Decision | Chosen | Record |
| --- | --- | --- |
| Isolation | Docker container | [0002](decisions/0002-docker-container-as-sandbox.md) |
| Base image | Latest Ubuntu LTS, pinned (`ubuntu:26.04`) | [0003](decisions/0003-pin-latest-ubuntu-lts.md) |
| Step user | Non-root `vsts` with passwordless sudo | [0004](decisions/0004-non-root-user-with-sudo.md) |
| Egress control | Internal network plus a forward proxy | [0005](decisions/0005-egress-through-allowlist-proxy.md) |
| Proxy | Squid | [0006](decisions/0006-squid-as-egress-proxy.md) |
| HTTPS filtering | By `CONNECT` host name, no decryption | [0007](decisions/0007-no-tls-interception.md) |
| Allowlist format | Plain-text domain list in the repo, ships empty | [0008](decisions/0008-plain-text-allowlist.md) |
| Orchestration | Docker Compose | [0009](decisions/0009-docker-compose-orchestration.md) |
| Primary input | Fully built (expanded) ADO YAML | [0011](decisions/0011-fully-built-yaml-primary-input.md) |
| Step types | Bash only. Every `task:` is rejected | [0012](decisions/0012-bash-only-steps.md) |
| Job isolation | All jobs share one container *(Proposed)* | [0014](decisions/0014-one-container-per-run.md) |
| Development method | Test first: failing test, then the artifact | [0016](decisions/0016-test-first.md) |
| Test language | bats-core, `<name>-test.bats` | [0019](decisions/0019-bats-core-for-tests.md) |
| Test dependencies | bats and its libraries installed with pnpm from their GitHub tags, pinned by the lockfile; pnpm pinned by `packageManager`, no corepack | [0034](decisions/0034-install-bats-from-github-tags.md) |
| Lint and format | Biome, for every file type it supports; Stop hook | [0030](decisions/0030-lint-and-format-with-biome.md) |
| Shell lint | ShellCheck 0.10+ installed on the host (no npm package), run by `scripts/check-shell.sh` | [0035](decisions/0035-shellcheck-on-the-host.md) |
| Branching | Every change in its own worktree and branch; merged into local `main` when the checks pass | [0031](decisions/0031-work-in-worktrees-merge-locally.md) |
| Decision records | Explicitly Proposed (draft) or decided (append-only) | [0026](decisions/0026-proposed-drafts-accepted-append-only.md) |
| Hook scripts | In `.claude/hooks/`; checkers stay in `scripts/` | [0027](decisions/0027-hooks-in-claude-hooks.md) |
| AGENTS.md size | Under 100 lines; detail in linked, binding docs and skills | [0028](decisions/0028-agents-md-index-under-100-lines.md) |
| Progress check | Git decides which files changed, including commits since progress.md's last commit | [0032](decisions/0032-git-decides-what-changed.md) |
| Session handoff | One file per session in `agent-sessions/`, one per issue and owner question; no file every session edits *(to be built; progress.md until then)* | [0033](decisions/0033-one-file-per-session-no-shared-files.md) |
| Build planning | One checked spec per component in `docs/specs/`, with exclusive file ownership and waves *(Proposed)* | [0036](decisions/0036-build-specs-in-docs-specs.md) |

When an open question below is answered, write a decision record for it, then remove the question from this document.

## 10. Open questions

1. **Proxy lifetime.** Should the proxy start and stop with each run (simple and isolated), or stay up across runs (faster)? Concurrent runs would also need separate logs per run.
2. **Domain fronting.** Should Squid peek at the TLS SNI without decrypting (`ssl_bump peek` plus `splice`) and reject a `CONNECT` whose SNI doesn't match the host? That costs more configuration but closes the gap in §7.
3. **Proxy-unaware tools.** Some tools ignore `HTTP(S)_PROXY`, such as Java/Maven (they need `-Dhttps.proxyHost`) and some Go and .NET tools. Should the image preconfigure the common ones (npm, pip, maven, gradle, dotnet), or should the docs explain how?
4. **Allowlist profiles.** Should there be several named lists (`allowlist.d/apt.txt`, `allowlist.d/github.txt`) that runs opt into, or stay with one file?
5. **Resource limits.** Should CPU and memory default to something close to a hosted agent (2 vCPU, 7 GB)?
6. **Other CI formats.** The rename to ci-sandbox leaves room for GitHub Actions workflows. Should the pipeline runner have a pluggable parser now, or wait until a second format is actually needed?
7. **ARM64 hosts.** Do we need multi-arch images for Apple Silicon and Windows on ARM? Optional tools such as pwsh and dotnet have arch-specific install steps.
8. **Windows path handling.** Docker Desktop on Windows needs care with bind-mount paths from PowerShell and Git Bash (for example `MSYS_NO_PATHCONV`). Should this be verified with a spike before building the wrappers?
9. **Getting the full YAML.** Should we provide a host-side helper (`bin/fetch-full-yaml`) that calls the ADO preview API with a PAT, or only document the manual download? The helper would run on the host, outside the sandbox and its allowlist.
10. **A fresh container per job.** Should each job get its own container, to match hosted agents, so software installed in one job doesn't leak into the next? That needs an orchestrator on the host, which passes output variables and workspace changes between containers.
11. **`container:` jobs and `services:`.** Should container jobs run as the given image behind the same proxy? Should service containers join `sandbox-internal`?
12. **Test runner location.** Tests run on the host, which on Windows means Git Bash with its path quirks. Should there instead be a `ci-sandbox-test` image that runs bats? It would need access to Docker, which the sandbox itself must never have, so it's a trade-off.

## 11. Suggested build order

The steps below are broken into build specs, with file ownership, acceptance lists and waves, in [specs/](specs/README.md) ([decision 0036](decisions/0036-build-specs-in-docs-specs.md), Proposed).

Every step is **test first** ([decision 0016](decisions/0016-test-first.md)): write the tests for the step's requirements, see them fail, then build the artifact until they pass. The [test-first skill](../.claude/skills/test-first/SKILL.md) describes the workflow.

1. **Collect real inputs first.** Download the full YAML of two or three real pipelines into `examples/pipelines/`, after removing any secrets. Rewrite any `task:` steps as bash steps. Record each pipeline's expected result in `tests/fixtures/pipelines/`. These are the acceptance tests for the primary goal, and they show which features matter.
2. **Test harness.** *Done 2026-11-27:* bats-core and its libraries (first vendored, now installed with pnpm), with `tests/helpers/` and `tests/run-all.sh`. The tooling tests are ported to bats, and `scripts/check-tests.sh` accepts only `*-test.bats`. *Done 2026-11-28:* pnpm at the root, with Biome as the first dependency ([decision 0030](decisions/0030-lint-and-format-with-biome.md)), and bats moved from the vendored copy to pnpm, from its GitHub tags ([decision 0034](decisions/0034-install-bats-from-github-tags.md)).
3. **Sandbox image:** tests for Ubuntu LTS, the non-root `vsts` user with sudo, and script mode (`tests/sudo-test.bats`). Then the `Dockerfile` and `entrypoint.sh`, run with `--network none`.
4. **Network boundary:** `tests/network-test.bats`, covering every case in the [verify-change skill](../.claude/skills/verify-change/SKILL.md). Then the proxy image, `compose.yaml` with both networks, and allowlist handling.
5. **Wrappers:** tests for `run-sandbox` (exit codes, mounts, blocked-host summary). Then `run-sandbox` (Bash) and `run-sandbox.ps1`.
6. **Runner, steps mode:** cases in `tests/runner-test.bats` (through `--plan`) and `tests/pipeline-test.bats` for `script`/`bash` steps, variables, conditions and logging commands. Then `run-pipeline.py`.
7. **Runner, pipeline mode:** tests for validation (rejecting non-bash steps and unexpanded templates), stages, jobs, `dependsOn`, output variables and matrix. Then extend `run-pipeline.py`.
8. **Optional toolchain:** tests that each build arg installs its tool. Then the build args. Then the README.

**Done means:** each pipeline in `examples/pipelines/` runs end to end with `run-sandbox pipeline`, and the result matches what it gets in ADO.
