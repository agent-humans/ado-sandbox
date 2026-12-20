# ci-sandbox architecture

**Status:** Draft, for planning. Nothing described here is built yet.
**Last updated:** 2026-12-13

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

ci-sandbox has no helper that downloads it: users get it in one of these two ways, and no code in this repository handles a personal access token or contacts Azure DevOps ([decision 0048](decisions/0048-document-full-yaml-download.md)).

Because ADO has already done the expansion, ci-sandbox doesn't need to reimplement template expansion or expression evaluation. It runs what ADO would run. All other features in this document are designed to serve this goal.

```bash
run-sandbox pipeline ./build/pipeline.full.yml
```

### Goals

- **Primary:** run a **fully built ADO YAML pipeline** (stages, jobs and steps) locally with one command. See [§4.3](#43-entry-point-and-pipeline-runner).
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
- **Parallel execution and multiple agents.** Jobs run one at a time, in dependency order, each in its own fresh container.
- **Other CI formats, for now.** The runner reads ADO YAML only, with no plugin interface for other formats. A second format needs its own decision ([decision 0045](decisions/0045-ado-only-until-second-format.md)).
- Acting as a hardened security boundary against a determined attacker (see [§7 Security model](#7-security-model)).
- Replacing CI. The sandbox is for fast feedback before pushing.

## 3. System overview

```text
 Host (Windows / Linux / macOS)
 ┌──────────────────────────────────────────────────────────────────┐
 │  bin/run-sandbox(.ps1): starts the proxy, calls run-pipeline.py  │
 │  bin/run-pipeline.py: plans; docker compose run once per job     │
 │                                                                  │
 │  ┌─ sandbox-internal (internal: true) ─┐                         │
 │  │                                     │                         │
 │  │  ┌─────────────┐     ┌───────────┐  │     egress (bridge)     │
 │  │  │  sandbox    │────▶│   proxy   │──┼─────────────────────────┼──▶ allowlisted
 │  │  │  (one job)  │HTTP │  (Squid)  │  │                         │    hosts only
 │  │  │  user: vsts │proxy│ SNI check │  │                         │
 │  │  └──────▲──────┘     └─────▲─────┘  │                         │
 │  └─────────┼──────────────────┼────────┘                         │
 │            │ bind mounts      │ read-only mount                  │
 │   workspace → /__w/_ci/source (ro), copied to /__w/1/s           │
 │   job folder → /__w/_ci/job   network/allowlist.txt              │
 │   results/<job>/a → /__w/1/a                                     │
 │   --packages → /packages (ro)                                    │
 └──────────────────────────────────────────────────────────────────┘
```

The design has two kinds of container and two networks. Both containers live only for one run: the proxy for the whole run ([decision 0037](decisions/0037-proxy-per-run.md)), and each sandbox container for one job ([decision 0038](decisions/0038-fresh-container-per-job.md)).

| Piece | Attached to | Role |
| --- | --- | --- |
| `sandbox` container | `sandbox-internal` only | Runs one job's steps as `vsts`. A new one is started for every job and removed afterwards |
| `proxy` container | `sandbox-internal` and `egress` | The only way out. Forwards requests to allowlisted hosts and refuses everything else |
| `sandbox-internal` network | — | Created with `internal: true`, so Docker gives it no gateway and no route out |
| `egress` network | — | A normal bridge network. Only the proxy uses it |

## 4. Components

### 4.1 Sandbox image (`Dockerfile`)

- Base: `ubuntu:26.04`, pinned.
- Layers, in order, for good build caching:
  1. **Base packages:** bash, sudo, git, jq, curl, wget, zip, unzip, ca-certificates, python3, pyyaml.
  2. **Agent user:** `vsts`, UID and GID 1001 as on hosted agents ([decision 0060](decisions/0060-fixed-vsts-uid-and-run-folder-cleanup.md)), with `NOPASSWD: ALL` in `/etc/sudoers.d/vsts`.
  3. **Optional tools,** each behind a build arg: `INSTALL_PWSH`, `INSTALL_AZCLI`, `INSTALL_NODE`, `INSTALL_DOTNET`, `EXTRA_APT_PACKAGES`.
  4. **Proxy settings:**
     - The `HTTP_PROXY`, `HTTPS_PROXY` and `NO_PROXY` variables, in both upper and lower case.
     - `/etc/apt/apt.conf.d/99proxy`.
     - The system gitconfig `http.proxy`.
     - `sudo` keeps the proxy variables (`Defaults env_keep`).
  5. **Sandbox scripts** from `sandbox/`.
  6. **Custom toolchain:** a user-editable section at the end.
- Entry point: `sandbox/entrypoint.sh`.
- Builds natively on **linux/amd64 and linux/arm64**. Architecture-specific steps use `TARGETARCH`, and an optional tool with no build for the architecture fails the build by name ([decision 0046](decisions/0046-native-builds-amd64-arm64.md)).
- Tools that ignore `HTTP(S)_PROXY`, such as Maven and Gradle, aren't preconfigured. The customize-toolchain skill explains how to configure them; one is preconfigured only when a real pipeline needs it, with a test ([decision 0042](decisions/0042-proxy-unaware-tools-documented.md)).

The build has normal network access. The allowlist only applies to runs.

### 4.2 Proxy image (`proxy/Dockerfile`, `proxy/squid.conf`)

- Base: the same pinned `ubuntu:26.04`, plus Squid built with TLS support (`squid-openssl`), which the SNI check needs.
- The policy in `squid.conf`, in summary:
  - Allow only `CONNECT` to port 443 and plain HTTP to port 80.
  - Allow only destinations matching `dstdomain` entries from `/etc/squid/allowlist.txt`, which is mounted from `network/allowlist.txt`.
  - Deny requests to IP literals.
  - **Check the TLS SNI** ([decision 0041](decisions/0041-check-tls-sni.md)): `ssl_bump peek` at step 1, then `splice` when the SNI matches the allowlist and `terminate` when it is missing or doesn't. The `bump` action is never used, so no TLS is decrypted ([decision 0007](decisions/0007-no-tls-interception.md)). If Squid needs a certificate to enable `ssl-bump` on its port, it is generated in the proxy image and never leaves it.
  - `http_access deny all` at the end.
- **Lifetime:** one proxy per run. `run-sandbox` starts it at the beginning of the run and removes it at the end, on every exit path ([decision 0037](decisions/0037-proxy-per-run.md)). It reads the allowlist when it starts, so each run uses the file as it is then.
- The access log is written where `run-sandbox` can read it, so it can report blocked hosts before the proxy is removed.
- Squid needs a syntax translation: a line `.example.com` in our file means "example.com and its subdomains", which Squid's `dstdomain` already supports. A small startup script checks the file and rejects unsupported entries before Squid starts.

### 4.3 Entry point and pipeline runner

The runner has two halves: an orchestrator on the host and a job runner in each job's container ([decision 0039](decisions/0039-host-side-orchestrator.md)). The sandbox containers never get the Docker socket; the host starts them.

| File | Runs on | Responsibility |
| --- | --- | --- |
| `bin/run-pipeline.py` | Host | Loads the input for all three modes, validates it, prints the plan, then runs each job in its own sandbox container (`docker compose run --rm`), passes output variables between jobs, collects results and artifacts, and reports |
| `sandbox/entrypoint.sh` | Container | Copies the read-only workspace from `/__w/_ci/source` to `/__w/1/s` (owned by `vsts`), sources `ado-env.sh`, switches to `vsts`, and starts `run-job.py` |
| `sandbox/ado-env.sh` | Container | Exports ADO predefined variables: `TF_BUILD`, `AGENT_*`, `BUILD_*`, `SYSTEM_*` |
| `sandbox/run-job.py` | Container | Reads the job description from `/__w/_ci/job` (steps and resolved variables), runs the steps, parses logging commands, and writes the job's result and output variables back there |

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
2. **Plan.** Sort stages by `dependsOn`, then sort jobs within each stage the same way. Expand `strategy: matrix` into one job per matrix entry. Expand `parallel` into copies of the job. All of these run one after another, each as a separate job.
3. **Run each job,** on the host:
   - Evaluate the job's `condition` against the results of the jobs it depends on.
   - Resolve variables, in this order: predefined variables, pipeline `variables:`, stage `variables:`, job `variables:`, then output variables from dependencies.
   - Write the job description to a new per-job folder and start a **fresh sandbox container** for the job ([decision 0038](decisions/0038-fresh-container-per-job.md)), limited to 2 CPUs and 7 GB unless overridden ([decision 0044](decisions/0044-hosted-agent-resource-limits.md)). Its `/__w/1/s` is a fresh copy of the workspace, and `/__w/1/b` and `/__w/_temp` start empty, as on a fresh hosted agent ([decision 0040](decisions/0040-fresh-workspace-copy-per-job.md)).
   - Inside the container, `run-job.py` runs the steps (see below). Variables set by earlier steps apply to later steps in the same job.
   - When the container exits, read the job's result and output variables. The container, and everything installed or changed in it, is removed.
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
| `checkout: self` / `checkout: none` | Not a script, but accepted because full YAML almost always contains one. `self` uses the job's copy of the workspace; `none` leaves `/__w/1/s` empty. Any other repository is rejected |
| `task:` | **Rejected.** Includes `Bash@3` and `CmdLine@2`: rewrite them as `bash:` steps |
| `publish:`, `download:`, `getPackage:`, `template:` | **Rejected.** `publish:` and `download:` are task shortcuts |
| `pwsh:`, `powershell:` | **Rejected** |

A rejected step fails validation, so nothing runs. There is no flag to skip unsupported steps. Silently skipping steps would make a local pass mean nothing.

Jobs share nothing except output variables, as on hosted agents. Each job starts from its own copy of the workspace, and its changes are discarded with its container. Each job's `/__w/1/a` is kept on the host, in the run's results folder, for the user to inspect, but it isn't passed to later jobs, because `publish:` and `download:` are rejected ([decision 0040](decisions/0040-fresh-workspace-copy-per-job.md)).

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
| Pipeline level: `trigger`, `pr`, `schedules`, `pool`, `resources.pipelines`, `lockBehavior`. Job level: `pool`, `workspace`, `uses`, `templateContext`, `cancelTimeoutInMinutes` | Accepted, with one warning per key in the plan and the run log, naming the key and where it is. They only say where and when ADO runs the pipeline. Nothing else unsupported is accepted ([decision 0059](decisions/0059-ado-placement-keys-accepted-with-warning.md)) |
| `container:` jobs, `services:` | Fail clearly, naming the key. May be revisited once the host-side orchestrator exists ([decision 0049](decisions/0049-reject-container-jobs-and-services.md)) |
| `template:`, `extends:`, `${{ }}` | Fail: the input isn't fully built |

#### Runner rules (binding, moved from AGENTS.md by decision 0028)

`bin/run-pipeline.py` runs all three modes, on the host. `steps` and `script` input becomes a pipeline with one stage and one job. `sandbox/run-job.py` runs one job's steps inside that job's container.

The runner:

- **Validates before running anything.**
  - It rejects input that isn't fully built (`template:`, `extends:`, or `${{` anywhere), and explains how to download the full YAML.
  - It rejects unsupported keys and every non-bash step, listing **all** offenders with their stage, job and display name.
  - It prints the plan: the stages, jobs and steps.
- **Runs stages and jobs one at a time,** in `dependsOn` order, **each job in a fresh container** with a fresh copy of the workspace (decisions 0038 and 0040). `strategy: matrix` and `parallel` are expanded and run in sequence. `deployment:` jobs run with the `runOnce` strategy.
- **Handles conditions** at stage, job and step level, with `succeeded()`, `failed()`, `succeededOrFailed()`, `always()`, `eq`/`ne`/`and`/`or`/`not`, `variables[...]`, `dependencies.*` and `stageDependencies.*`.
- **Honors step properties:** `displayName`, `env`, `workingDirectory`, `condition`, `continueOnError`, `enabled`, `timeoutInMinutes`. Each step runs as a temporary script with `bash --noprofile --norc -e -o pipefail`.
- **Resolves variables:**
  - ADO predefined variables (`TF_BUILD=True`, `AGENT_*`, `BUILD_*`, `SYSTEM_*`);
  - `variables:` at pipeline, stage and job level;
  - values given with `--var` and `--var-file`, which replace variable groups and secrets;
  - output variables passed between jobs and stages, carried by the orchestrator from one job's container to the next.

  It expands `$(var)` in step bodies before running them.
- **Parses logging commands:** `##vso[task.setvariable]` (including `isOutput=true`), `##vso[task.logissue]` and `##vso[task.complete]`. It prints `##[group]`, `##[error]` and `##[warning]` readably.
- **Accepts with a warning** the keys that only say where and when ADO runs the pipeline (the feature table above lists them), one warning per key in the plan and the run log; it ignores nothing silently (decision 0059). It **rejects** `container:` jobs, `services:` (decision 0049), variable `group:` entries without a local value, and checkouts of other repositories.
- **Reports** a summary table (stage → job → result and duration). The exit code is 0 only when the result is `Succeeded` or `SucceededWithIssues`.

### 4.4 Host wrapper (`bin/run-sandbox`, `bin/run-sandbox.ps1`)

This is the only command users need. It:

1. Builds the images if they are missing or out of date, for the host's architecture.
2. Picks this run's Compose project, the first free name of `ci-sandbox`, `ci-sandbox-2`, ... ([decision 0052](decisions/0052-own-compose-project-per-concurrent-run.md)), and starts its proxy ([decision 0037](decisions/0037-proxy-per-run.md)).
3. Calls `bin/run-pipeline.py` with the mode, the input file and the options (`--var`, `--var-file`, `--packages`, `--image`, `--cpus`, `--memory`, `--repo`). It starts one sandbox container per job.
4. Reads the proxy's denied requests for this run and prints a summary.
5. Stops and removes the proxy, on every exit path, including Ctrl+C.
6. Exits with the runner's exit code.

`run-sandbox clean` removes old run folders, using a throwaway container for files a job wrote as `vsts` (UID 1001) that the host user can't delete ([decision 0060](decisions/0060-fixed-vsts-uid-and-run-folder-cleanup.md)).

The Bash and PowerShell versions must behave the same. Keep the logic in `bin/run-pipeline.py`, Compose and the container, so the two wrappers stay thin.

**Windows paths.** Before the wrappers are built, a short spike on the Windows machine checks the read-only workspace mount, the read-write results mount and the paths passed to `docker compose run`, from both Git Bash and PowerShell 5.1+. Its findings go in this section, and any choice they force gets a decision record ([decision 0047](decisions/0047-windows-path-spike.md)).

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
├── runner-test.bats          bin/run-pipeline.py through its CLI and --plan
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
| Skips | Only `require_docker`, `require_windows` (for Windows path checks) and `require_connection` (for real Azure sign-ins, when `CI_SANDBOX_TEST_CONNECTION` is unset; [decision 0056](decisions/0056-local-service-connections-for-az.md)) may skip, and each prints why. A skipped test is unverified, never passed |
| Red proof | `scripts/check-red.sh <test>` or `--all` deletes the covered artifacts in a throwaway copy and requires each test to fail, which catches vacuous tests ([decision 0023](decisions/0023-guard-enforcement-and-prove-red.md)) |
| Isolation | Each test creates what it needs in `$BATS_TEST_TMPDIR` and starts from a clean sandbox container. Tests don't depend on each other's order |
| Output | The default pretty output locally; `--formatter junit` once CI exists |

**Where tests run.** On the host, in Bash (Git Bash on Windows), driving `docker compose` and `bin/run-sandbox`. There is no test image, so no container gets the Docker socket, and Windows path quirks are handled in `tests/helpers/common.bash` ([decision 0050](decisions/0050-tests-run-on-host.md)). The bats libraries come from `node_modules/`, so the host needs Bash, Docker, Python 3.12+ with pyyaml (the runner runs on the host), and Node.js with pnpm. The suite itself needs no network access, apart from building the images and the first `pnpm install` (from GitHub). The network tests use a test allowlist with one known host.

**Testing the runner.** There are no Python unit tests. `runner-test.bats` calls `bin/run-pipeline.py --plan` on fixture pipelines, on the host and without Docker, and checks:

- which inputs are rejected, and the messages that name every offending step;
- the planned order of stages and jobs (`dependsOn`, matrix);
- conditions, and variable resolution.

`pipeline-test.bats` runs the real thing end to end in the sandbox.

## 5. Run flow

Example: `run-sandbox pipeline build/pipeline.full.yml`

1. **`run-sandbox`** builds the images if needed and runs `docker compose up -d proxy`. The proxy loads the allowlist.
2. **`bin/run-pipeline.py`**, on the host, loads the pipeline, validates it and prints the plan. Nothing has run yet; a rejected step or unsupported key stops the run here.
3. **For each job,** in order, the runner evaluates its condition, resolves its variables, writes the job description to a new per-job folder, and runs `docker compose run --rm sandbox` with these mounts: the workspace (read-only), the per-job folder, and the job's artifacts folder.
4. **In the job's container,** `entrypoint.sh` copies the workspace to `/__w/1/s` and starts `run-job.py` as `vsts`. Each step's network traffic goes through the proxy, which allows or denies each `CONNECT`. When the steps finish, `run-job.py` writes the job's result and output variables, and the container is removed.
5. **The runner** reads the job's result and output variables, then moves on to the next job (step 3).
6. **After the last job,** the runner prints the summary table. `run-sandbox` reads the proxy's denied log, prints the blocked-host summary, removes the proxy, and exits with the runner's exit code.

## 6. Filesystem layout inside the sandbox

Paths follow a hosted ADO agent's `_work` layout, so scripts that use ADO variables find what they expect.

| Path | Variable | Source |
| --- | --- | --- |
| `/__w/1/s` | `BUILD_SOURCESDIRECTORY`, `SYSTEM_DEFAULTWORKINGDIRECTORY` | Container-local copy of the host workspace, made when the job starts |
| `/__w/1/a` | `BUILD_ARTIFACTSTAGINGDIRECTORY` | Bind mount of this job's folder in the run's results folder, read-write. Kept after the run |
| `/__w/1/b` | `BUILD_BINARIESDIRECTORY` | Container-local |
| `/__w/_temp` | `AGENT_TEMPDIRECTORY` | Container-local |
| `/__w/_ci/source` | — | Host workspace, bind mount, **read-only**. Only `entrypoint.sh` reads it |
| `/__w/_ci/job` | — | Bind mount of the per-job folder: the job description in, the result and output variables out |
| `/packages` | — | `--packages <dir>`, read-only, optional |

Every job starts from a clean container, removed afterwards with `--rm` ([decision 0038](decisions/0038-fresh-container-per-job.md)). Software installed with `sudo` and every change to `/__w/1/s` are lost when the job ends, as on a hosted agent. The host workspace is never changed. Only `/__w/1/a` comes back to the host ([decision 0040](decisions/0040-fresh-workspace-copy-per-job.md)).

**Results folder** ([decision 0053](decisions/0053-run-folders-grouped-by-repository.md)). Each run gets a folder in the ci-sandbox checkout, `runs/<repo>/<n>/` (git-ignored), with one subfolder per job, named after its stage and job, mounted at that job's `/__w/1/a`. `<repo>` is the name given with `--repo <name>`, or else the name of the git repository holding the workspace (its top-level folder's name), made safe for a folder name. `<n>` counts per repository: a new run takes that repository's highest number plus one. The runner prints the folder at the start and in the summary. Nothing is deleted automatically.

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
- **Host-header domain fronting.** The proxy checks the host name in `CONNECT` and the TLS SNI ([decision 0041](decisions/0041-check-tls-sni.md)), which closes SNI-based fronting. A client can still send an allowlisted SNI and then ask a CDN for a different site in the encrypted HTTP `Host` header. Only decryption could see that, and the proxy never decrypts.
- **Container escape.** Kernel or Docker vulnerabilities are out of scope. Use a trusted runtime and keep Docker updated.
- **The results folder.** The workspace is mounted read-only, so a run can't change it, but each job can write anything to its own artifacts folder on the host.
- **Disk exhaustion.** Each job's container is limited to 2 CPUs and 7 GB of memory by default ([decision 0044](decisions/0044-hosted-agent-resource-limits.md)), but disk use isn't limited.

### Invariants

These must stay true. Each one has a test in `tests/network-test.bats`.

1. Every sandbox container is attached to no network except `sandbox-internal`.
2. Every sandbox container has no added capabilities, is not privileged, and does not get the Docker socket.
3. The proxy denies by default. An empty allowlist means no outbound traffic.
4. The proxy never connects to IP literals or to ports other than 80 and 443.
5. The proxy terminates a TLS connection whose SNI is missing or not on the allowlist, even when the `CONNECT` host is allowlisted. It never decrypts.

## 8. Configuration

| What | Where | Who changes it |
| --- | --- | --- |
| Toolchain | `Dockerfile` build args and the custom section | Users, through PRs |
| Outbound hosts | `network/allowlist.txt` | Repository owner, through reviewed PRs |
| Proxy policy | `proxy/squid.conf` | Maintainers only. Changes must update this document |
| Image to run | `run-sandbox --image <name>` | Users, per run |
| Offline packages | `run-sandbox --packages <dir>` | Users, per run |
| Run results | `runs/<repo>/<n>/` in the ci-sandbox checkout, one subfolder per job; `run-sandbox --repo <name>` sets `<repo>` | Written by the runner; users delete old runs ([0053](decisions/0053-run-folders-grouped-by-repository.md)) |
| CPU and memory per job | `run-sandbox --cpus <n> --memory <size>`; default 2 CPUs and 7 GB | Users, per run ([0044](decisions/0044-hosted-agent-resource-limits.md)) |
| Context window shown at the end of each turn | `CI_SANDBOX_CONTEXT_WINDOW` (tokens) overrides the assumed window | Users, per environment ([0022](decisions/0022-report-context-window-at-stop.md)) |
| Failure log | The "Failed attempts" section of each session's file in `agent-sessions/`: failed implementation attempts, recorded by `.claude/hooks/failure-hook.sh` (failed green test runs) or by agents (`note`) | The session's hook and agent add lines and `Lesson:` lines; other sessions never edit it ([0021](decisions/0021-failures-are-implementation-failures.md), [0033](decisions/0033-one-file-per-session-no-shared-files.md)) |
| Lint and format rules | `biome.json`, checked by `scripts/check-lint.sh` (`pnpm lint`) | Maintainers, through PRs ([0030](decisions/0030-lint-and-format-with-biome.md)) |
| Variable groups and secrets | `run-sandbox --var NAME=value`, `--var-file <file>` | Users, per run. Never committed |

## 9. Key decisions

Each decision has a full record (context, alternatives, consequences) in [decisions/](decisions/README.md). Decided records are append-only, Proposed records are drafts ([decision 0026](decisions/0026-proposed-drafts-accepted-append-only.md)), and the records are the authority on why. These tables are only a summary.

**Records before 0055** (hand-written, kept as it was when the table became generated; their records have no `Summary:` line):

| Decision | Chosen | Record |
| --- | --- | --- |
| Isolation | Docker container | [0002](decisions/0002-docker-container-as-sandbox.md) |
| Base image | Latest Ubuntu LTS, pinned (`ubuntu:26.04`) | [0003](decisions/0003-pin-latest-ubuntu-lts.md) |
| Step user | Non-root `vsts` with passwordless sudo | [0004](decisions/0004-non-root-user-with-sudo.md) |
| Step user IDs | `vsts` is UID and GID 1001, fixed at build time; `run-sandbox clean` removes run folders the host user can't | [0060](decisions/0060-fixed-vsts-uid-and-run-folder-cleanup.md) |
| Allowlist entries | Lowercased, one trailing dot stripped, then checked; trailing comments refused | [0058](decisions/0058-allowlist-entries-follow-fqdn-conventions.md) |
| ADO placement keys | `trigger`, `pool` and the like accepted with one warning each; nothing ignored silently | [0059](decisions/0059-ado-placement-keys-accepted-with-warning.md) |
| Example and fixture steps | Each `bash:`/`script:` body is one call to a script file in the repository, checked by `scripts/check-conventions.sh` | [0057](decisions/0057-bash-steps-call-script-files.md) |
| Expected results | Recorded from real ADO runs for real pipelines; hand-written for synthetic ones; a synthetic Azure bash pipeline counts as an acceptance pipeline | [0061](decisions/0061-acceptance-pipelines-and-expected-results.md) |
| Fixture formatting | `examples/pipelines/` and `tests/fixtures/` excluded from Biome | [0062](decisions/0062-exclude-fixture-yaml-from-biome.md) |
| Egress control | Internal network plus a forward proxy | [0005](decisions/0005-egress-through-allowlist-proxy.md) |
| Proxy | Squid | [0006](decisions/0006-squid-as-egress-proxy.md) |
| HTTPS filtering | By `CONNECT` host name, no decryption | [0007](decisions/0007-no-tls-interception.md) |
| SNI check | Peek at the SNI; splice if allowlisted, terminate otherwise; never decrypt | [0041](decisions/0041-check-tls-sni.md) |
| Proxy lifetime | Started and stopped with each run | [0037](decisions/0037-proxy-per-run.md) |
| Allowlist format | Plain-text domain list in the repo, ships empty | [0008](decisions/0008-plain-text-allowlist.md) |
| Allowlist files | One file; no profiles | [0043](decisions/0043-single-allowlist-file.md) |
| Orchestration | Docker Compose | [0009](decisions/0009-docker-compose-orchestration.md) |
| Primary input | Fully built (expanded) ADO YAML | [0011](decisions/0011-fully-built-yaml-primary-input.md) |
| Step types | Bash only. Every `task:` is rejected | [0012](decisions/0012-bash-only-steps.md) |
| Job isolation | A fresh container per job (one container per run was rejected: [0014](decisions/0014-one-container-per-run.md)) | [0038](decisions/0038-fresh-container-per-job.md) |
| Orchestrator | `bin/run-pipeline.py` on the host; `sandbox/run-job.py` in each job's container | [0039](decisions/0039-host-side-orchestrator.md) |
| Workspace | Read-only mount, copied per job; only `/__w/1/a` comes back | [0040](decisions/0040-fresh-workspace-copy-per-job.md) |
| `container:` jobs, `services:` | Rejected for now | [0049](decisions/0049-reject-container-jobs-and-services.md) |
| Other CI formats | ADO only, until a second format is needed | [0045](decisions/0045-ado-only-until-second-format.md) |
| Full YAML | Downloaded by the user; no fetch helper | [0048](decisions/0048-document-full-yaml-download.md) |
| Results folder | `runs/<repo>/<n>/` in the ci-sandbox checkout, numbered per repository, kept until deleted (replaces [0051](decisions/0051-numbered-run-folders-in-checkout.md)) | [0053](decisions/0053-run-folders-grouped-by-repository.md) |
| Concurrent runs | Each run gets its own Compose project: `ci-sandbox`, `ci-sandbox-2`, ... | [0052](decisions/0052-own-compose-project-per-concurrent-run.md) |
| Resource limits | 2 CPUs and 7 GB per job by default | [0044](decisions/0044-hosted-agent-resource-limits.md) |
| Architectures | Native builds on amd64 and arm64 | [0046](decisions/0046-native-builds-amd64-arm64.md) |
| Proxy-unaware tools | Documented; preconfigured only when a real pipeline needs it | [0042](decisions/0042-proxy-unaware-tools-documented.md) |
| Windows paths | Spike before building the wrappers | [0047](decisions/0047-windows-path-spike.md) |
| Development method | Test first: failing test, then the artifact | [0016](decisions/0016-test-first.md) |
| Test language | bats-core, `<name>-test.bats` | [0019](decisions/0019-bats-core-for-tests.md) |
| Test dependencies | bats and its libraries installed with pnpm from their GitHub tags, pinned by the lockfile; pnpm pinned by `packageManager`, no corepack | [0034](decisions/0034-install-bats-from-github-tags.md) |
| Lint and format | Biome, for every file type it supports; Stop hook | [0030](decisions/0030-lint-and-format-with-biome.md) |
| Shell lint | ShellCheck 0.10+ installed on the host (no npm package), run by `scripts/check-shell.sh` | [0035](decisions/0035-shellcheck-on-the-host.md) |
| Branching | Every change in its own worktree and branch; merged into local `main` when the checks pass | [0031](decisions/0031-work-in-worktrees-merge-locally.md) |
| Test location | On the host; no test image | [0050](decisions/0050-tests-run-on-host.md) |
| Decision records | Explicitly Proposed (draft) or decided (append-only) | [0026](decisions/0026-proposed-drafts-accepted-append-only.md) |
| Hook scripts | In `.claude/hooks/`; checkers stay in `scripts/` | [0027](decisions/0027-hooks-in-claude-hooks.md) |
| AGENTS.md size | Under 100 lines; detail in linked, binding docs and skills | [0028](decisions/0028-agents-md-index-under-100-lines.md) |
| Progress check | Git decides which files changed, including commits since progress.md's last commit | [0032](decisions/0032-git-decides-what-changed.md) |
| Session handoff | One file per session in `agent-sessions/`, one per issue and owner question; no file every session edits *(to be built; progress.md until then)* | [0033](decisions/0033-one-file-per-session-no-shared-files.md) |
| Build planning | One checked spec per component in `docs/specs/`, with exclusive file ownership and waves | [0054](decisions/0054-build-specs-in-docs-specs.md) |
| Service connections | Azure service principal files on the host; a `--connections` mapping file names one per job, and each mapped job signs in to `az` before its first step; no task runs | [0056](decisions/0056-local-service-connections-for-az.md) |
| Shared registries | New decision records named by date and slug; the decision index, this table and the spec table generated by a script *(to be built by the shared-files spec)*; only the coordinator changes a spec's Status, at merge | [0055](decisions/0055-dated-decision-records-generated-registries.md) |

**Records with a `Summary:` line** (generated by `scripts/gen-registries.sh` from each record's `- **Summary:** <Decision>: <Chosen>` line; never edit it by hand):

<!-- generated by scripts/gen-registries.sh: do not edit -->
| Decision | Chosen | Record |
| --- | --- | --- |
| Variables env.sh keeps for login.sh | `CI_SANDBOX_CONN_NAME` and `CI_SANDBOX_CONN_CERT_PEM`, masked by the job runner | [2026-12-20](decisions/2026-12-20-env-sh-keeps-login-variables.md) |
| Merging generated tables | conflicts stay inside the generated blocks, and `scripts/gen-registries.sh` clears them; no merge driver | [2026-12-20](decisions/2026-12-20-generated-table-merge-conflicts.md) |
<!-- end generated -->

When an open question below is answered, write a decision record for it, then remove the question from this document.

## 10. Open questions

The twelve questions open before 2026-11-28 are answered by decisions 0037 to 0050, and the two that followed by 0052 and 0053. Still open:

1. **Which host folder is the workspace.** The design mounts "the host workspace", and `<repo>` defaults to the name of its git repository ([decision 0053](decisions/0053-run-folders-grouped-by-repository.md)), but no document says how the workspace is chosen. Is it the git repository holding the current directory, the one holding the pipeline file, the current directory itself, or a `--workspace <dir>` option?

## 11. Suggested build order

The steps below are broken into build specs, with file ownership, acceptance lists and waves, in [specs/](specs/README.md) ([decision 0054](decisions/0054-build-specs-in-docs-specs.md)).

Every step is **test first** ([decision 0016](decisions/0016-test-first.md)): write the tests for the step's requirements, see them fail, then build the artifact until they pass. The [test-first skill](../.claude/skills/test-first/SKILL.md) describes the workflow.

1. **Collect real inputs first.** Download the full YAML of two or three real pipelines into `examples/pipelines/`, after removing any secrets. Rewrite any `task:` steps as bash steps. Record each pipeline's expected result in `tests/fixtures/pipelines/`. These are the acceptance tests for the primary goal, and they show which features matter.
2. **Test harness.** *Done 2026-11-27:* bats-core and its libraries (first vendored, now installed with pnpm), with `tests/helpers/` and `tests/run-all.sh`. The tooling tests are ported to bats, and `scripts/check-tests.sh` accepts only `*-test.bats`. *Done 2026-11-28:* pnpm at the root, with Biome as the first dependency ([decision 0030](decisions/0030-lint-and-format-with-biome.md)), and bats moved from the vendored copy to pnpm, from its GitHub tags ([decision 0034](decisions/0034-install-bats-from-github-tags.md)).
3. **Sandbox image:** tests for Ubuntu LTS, the non-root `vsts` user with sudo, the read-only workspace copied to `/__w/1/s`, and the default CPU and memory limits (`tests/sudo-test.bats`). Then the `Dockerfile` and `entrypoint.sh`, run with `--network none`. The `Dockerfile` must build on amd64 and arm64.
4. **Network boundary:** `tests/network-test.bats`, covering every case in the [verify-change skill](../.claude/skills/verify-change/SKILL.md), including the SNI check. Then the proxy image, `compose.yaml` with both networks, and allowlist handling.
5. **Wrappers:** first the Windows path spike ([decision 0047](decisions/0047-windows-path-spike.md)). Then tests for `run-sandbox` (exit codes, mounts, the proxy started and removed per run, blocked-host summary). Then `run-sandbox` (Bash) and `run-sandbox.ps1`.
6. **Runner, steps mode:** cases in `tests/runner-test.bats` (through `--plan`) and `tests/pipeline-test.bats` for `script`/`bash` steps, variables, conditions and logging commands. Then `bin/run-pipeline.py` and `sandbox/run-job.py`.
7. **Runner, pipeline mode:** tests for validation (rejecting non-bash steps, unexpanded templates, `container:` and `services:`), stages, jobs, `dependsOn`, a fresh container per job (software installed in one job is missing in the next; workspace changes don't carry over), output variables, artifacts kept per job, and matrix. Then extend both runner files.
8. **Optional toolchain:** tests that each build arg installs its tool. Then the build args. Then the README.

**Done means:** each pipeline in `examples/pipelines/` runs end to end with `run-sandbox pipeline`, and the result matches what it gets in ADO.
