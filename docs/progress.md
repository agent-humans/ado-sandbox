# Progress

**Last updated:** 2026-12-13 (the owner's spec-review answers of 2026-12-13 written into PR #3's specs and recorded as decisions 0057–0062, plus the last service-connections answer in Proposed 0056; 11 Open questions remain)

The handoff between sessions. It describes **only the present**, and is rewritten at the end of every session so it stays true (decision 0024). History goes in [session-log.md](session-log.md); failed implementation attempts go in [failures.md](failures.md).

## Current state

**Phase:** Planning is done and the tooling is in place. The twelve original open questions and Proposed decision 0014 were settled on 2026-11-28 (decisions 0037–0053; 0014 Rejected, 0051 superseded). **No sandbox code exists yet**: no Dockerfile, proxy, Compose file, `sandbox/`, `bin/` or examples. The build is planned as 12 specs in `docs/specs/` (decision 0054, Proposed), checked by `scripts/check-specs.sh`: `shared-files` (wave 0) is Ready, the other 11 are Draft with 11 open questions between them; egress-proxy, runner-plan, sandbox-image, fixtures and service-connections have none left and await the owner's approval as Ready. Owner rules from the 2026-12-13 review: allowlist entries are lowercased and lose one trailing dot (0058); ADO placement keys such as `pool` are accepted with a warning, nothing is ignored silently (0059); `vsts` is UID/GID 1001 and `run-sandbox clean` removes run folders (0060); expected results come from real ADO runs for real pipelines, by hand for synthetic ones, and `synthetic-azure-bash` counts as an acceptance pipeline (0061); fixture YAML is excluded from Biome (0062); bash steps in examples and fixtures call a script file, enforced by `scripts/check-conventions.sh` once the fixtures spec builds it (0057; not in AGENTS.md, which is at 100 lines). `service-connections` (wave 1, the owner's priority; decision 0056, Proposed) signs each mapped job in to `az` from an Azure service principal file on the host; a `--connections` mapping file names the connection per job (runner-plan matches it, pipeline-mode hands each job its own). `.vscode/settings.json` highlights `*.bats` as shell. `README.md` is the user-facing overview: it is marked as planning, shows the planned usage, and documents the build args.

**Design in short:** each job runs in a fresh sandbox container (0038), started by `bin/run-pipeline.py` on the host; `sandbox/run-job.py` runs the steps inside (0039). The workspace is mounted read-only and copied per job; only each job's `/__w/1/a` comes back (0040), into `runs/<repo>/<n>/<stage.job>/` in the ci-sandbox checkout, named after the pipeline's repository (or `--repo`), numbered per repository and kept until deleted (0053, superseding 0051). Each run gets its own Compose project, `ci-sandbox`, `ci-sandbox-2`, ... (0052). One proxy per run (0037), with an SNI check and no decryption (0041). 2 CPUs and 7 GB per job by default (0044). Native amd64 and arm64 builds (0046).

| Area | State |
| --- | --- |
| Docs | `AGENTS.md` (source of truth and index, 100 of 100 lines: 0028), `docs/architecture.md` (draft design; runner rules in §4.3; one open question in §10), `docs/network.md`, `docs/layout.md`, `docs/specs/` (task table, `interfaces.md`, 12 specs: 0054), decision records 0001–0062, with 0054 and 0056 Proposed (0055: new records are named by date and slug once the shared-files spec builds it; until then they take the next number; 0033 replaces this file, the session log and the failures log with per-session files; not built yet) (each explicitly Proposed, a draft, or decided and append-only: 0026), the append-only `docs/session-log.md` and `docs/failures.md` (three entries from PR #1, each explained by a `Lesson:` line; no real failed attempts). `eval/agent-text/` holds the stopped agent-text eval (decision 0036): harness, tasks, probes, inventory, pre-registration and the labelled pilot; its `README.md` says it was stopped, its results were lost, and it is to be rerun after build wave 2. Nothing was pruned on its strength |
| Git | `main` tracks `origin` (https://github.com/agent-humans/ado-sandbox). It holds `biome-lint` (0029, 0030), `worktree-workflow` (0031), `list-vendor-folder-contents` (0032), `session-files` (0033), `bats-pnpm` (0034, 0035), a merge of `origin/main` (PR #1; its decisions 0029 and 0030 left out of the tree, still in history at 1de418a), PR #2 (rules as code, 0036), the planning decisions of the local branch `repo-status-review` (written as 0031–0047 on top of PR #1, ported as 0037–0053, PR #4), and PR #3 (build specs, its 0036 renumbered to 0054; 0055; 0056). The owner asked for the pending PRs to be merged through GitHub. Every change is made in its own worktree and branch, committed when the checks pass, and merged when they pass (decision 0031); push only when asked |
| Package manager | pnpm at the root (decision 0034): `package.json` pins `pnpm@12.23.0` with `packageManager`, `pnpm-lock.yaml` is committed, `node_modules/` is git-ignored. No corepack. Dependencies: Biome (npm), and bats-core 1.14.0, bats-support 0.3.0, bats-assert 2.2.4 and bats-file 0.4.0 from their GitHub tags, pinned to commits (npm's `bats-file` is a security placeholder). Each clone or worktree needs `pnpm install --frozen-lockfile` |
| Lint | Biome 2.6.9 (decision 0030), configured by `biome.json`: every type it supports (JSON, YAML, JS/TS, CSS, GraphQL, HTML) except Markdown, `vendor/` excluded. `scripts/check-lint.sh` (`pnpm lint`) runs it, as does a Stop hook. Today it checks 4 JSON files |
| Tests | bats-core 1.14.0 from `node_modules/` (decision 0034); the vendored copy is deleted. 14 test files, 193 tests. On macOS: `tests/run-all.sh` 193 of 193 pass, `scripts/check-red.sh --all` proves all 14 files red, and `scripts/check-shell.sh` (ShellCheck 0.11.0, decision 0035) passes on all 35 shell files. Not yet run on Windows since 0029, including whether pnpm's bats shim works in Git Bash |
| Enforcement (Claude Code hooks) | Before an Edit or Write: an artifact needs a covering test. After a `.md` edit: docs check. At Stop: docs check (progress.md updated after every changed file; in git, git decides what changed, commits included: 0032), test coverage, guards, Biome lint, context window report. At SessionStart: recent failures, guard warnings. After a failed Bash command: failed green attempts are recorded |
| Skills | `update-docs`, `test-first`, `customize-toolchain`, `verify-change`. All binding and linked from `AGENTS.md`; `check-docs.sh` fails if a skill isn't linked |
| Scripts | Checkers in `scripts/`: `check-docs.sh` (also runs `check-specs.sh` on `docs/specs/`: 0054), `check-specs.sh`, `check-tests.sh`, `check-guards.sh`, `check-red.sh`, `check-lint.sh`, `check-shell.sh` (run by hand and by verify-change; no hook), `check-conventions.sh` (Stop hook: the mechanical conventions and hard requirements, decision 0036; it checks every file under `sandbox/` and `bin/run-pipeline.py` for installs (0039), and that `compose.yaml` mounts the workspace only read-only at `/__w/_ci/source`, never at `/__w/1/s` (0040)), `doctor.sh` (now also reports node, pnpm and biome). Hook scripts in `.claude/hooks/` (decision 0027), including `bash-hook.sh` (blocks piped test runs and `sed -i`/`perl -i`). CI (`.github/workflows/checks.yml`) runs every checker and the suite on each push and pull request, unpacking downloads in `$RUNNER_TEMP` so the checkout stays clean. All are artifacts, covered by tests |

## Environment

From `bash scripts/doctor.sh --markdown`, on the owner's Windows machine (Git Bash), before this session; node and pnpm checked by hand:

| Tool | Status | Details |
| --- | --- | --- |
| bash | ok | GNU bash 5.2.37 (msys) |
| git | ok | 2.50.0.windows.2 |
| docker | ok | Docker 24.0.7; **daemon NOT running** at last check |
| docker compose | ok | v2.23.3-desktop.2 |
| python3 | ok | Python 3.12.4 |
| pyyaml | ok | 6.0.3 |
| shellcheck | **missing** | not on PATH; install 0.10+ with `winget install koalaman.shellcheck` or `scoop install shellcheck` (decision 0035) |
| bats | **missing** | now comes with `pnpm install` (decision 0034); the vendored copy this machine used is deleted |
| node | ok | v25.2.1 (nvm4w). Node 25+ has no corepack, hence decision 0029 |
| pnpm | **missing** | install pnpm 10+ (for example `npm install -g pnpm`), then `pnpm install --frozen-lockfile` |
| biome | **missing** | comes with `pnpm install` |
| windows | note | Git Bash with cygpath; watch for path conversion and CRLF (git `core.autocrlf=true`; `.gitattributes` forces LF) |

On the macOS machine (Darwin 27.2, arm64), from `bash scripts/doctor.sh --markdown` on 2026-12-05 and again on 2026-12-12: every tool ok. Node, pnpm, bash 5 and ShellCheck come from Homebrew; Docker runs through Colima:

| Tool | Status | Details |
| --- | --- | --- |
| bash | ok | GNU bash 5.3.20 (Homebrew, first on PATH). The system bash 3.2 can't run the scripts (`mapfile`) |
| git | ok | 2.50.1 (Apple Git-155) |
| docker | ok | Docker 29.10.1 through Colima (daemon running) |
| docker compose | ok | 5.8.1 |
| python3 | ok | Python 3.14.6 |
| pyyaml | ok | 6.0.4 |
| shellcheck | ok | 0.11.0 (Homebrew) |
| bats | ok | Bats 1.14.0 (`node_modules`) |
| node | ok | v26.13.1 (Homebrew) |
| pnpm | ok | 12.23.0 (Homebrew) |
| biome | ok | 2.6.9 (`node_modules`) |

## Awaiting the repository owner

Don't resolve these yourself (`AGENTS.md`, "Working with the repository owner").

1. **Which host folder is the workspace** (`docs/architecture.md` §10, question 1): the git repository of the current directory, of the pipeline file, the current directory, or a `--workspace` option? The default `<repo>` name for run folders depends on it (0053). It blocks the wrappers, not the sandbox image or network steps.
2. **The Windows path spike** (decision 0047), on the Windows machine with Docker running, before the wrappers are built.
3. **Renaming the folder** from `ado-sandbox` to `ci-sandbox`. Claude Code keys transcripts and memory by folder path, so renaming starts fresh from Claude Code's point of view.
4. **Installing ShellCheck 0.10+ on the Windows machine** (decision 0035; done on the Mac), and **starting Docker**, which is needed for every sandbox test.
5. **Installing pnpm on the Windows machine** (decision 0034), then `pnpm install --frozen-lockfile`, which downloads from the npm registry and GitHub. Until then, no tests can run there, and the Biome Stop hook blocks once per turn.
6. **Real fully built pipelines** for `examples/pipelines/`, with secrets removed, each with its expected result recorded from a real ADO run (`docs/architecture.md` §11 step 1, decision 0061). They no longer block the fixtures spec: `synthetic-azure-bash` counts as one acceptance pipeline, and real ones are added as the owner supplies them.
7. **Should macOS be a supported dev host?** Its toolchain is complete (Docker through Colima). If it is supported, bash 5 from Homebrew is a requirement there.
8. **Markdown and Biome** (decision 0030). Biome 2.6 can format Markdown, but it pads table separators (`| ---------- |`) against the update-docs `| --- |` rule, and it would rewrite append-only decision records. Markdown is excluded for now. Keep it excluded, or change the table rule and exclude only `docs/decisions/`?
9. **Decision 0054 (build specs in `docs/specs/`) is Proposed,** and 11 questions are still open in the specs' `## Open` sections: compose-network 2 (test upstream; the `CI_SANDBOX_ALLOWLIST` override), host-wrapper 2 (default workspace, item 1; rebuilds), host-wrapper-ps1 2 (testing off Windows; PowerShell 7), pipeline-mode 1 (variable file format), runner-exec 2 (other logging commands; job timeout), toolchain-args 2 (default versions; README owner). **Approving as Ready:** egress-proxy, runner-plan, sandbox-image, fixtures and service-connections have no open questions left. Choices made while writing the 2026-12-13 answers, listed in PR #3 for review: the `warnings` field (replacing `ignored`) with one `ado-only-key` entry per occurrence; `run-sandbox clean <repo>[/<n>] | --all`, host removal first and a `--network none` root container only for what's left; the `requires` key in expected files; `require_connection` in a new `tests/helpers/connections.bash` owned by service-connections; the fixtures spec owning `scripts/check-conventions.sh`, its test and `biome.json`; the `# conventions: inline-bash (<reason>)` exemption line; arguments and ADO macros allowed after the script path.
10. **Decision 0056 (local service connections for `az`) is Proposed.** The owner answered three of its questions on 2026-12-12 (a service principal file only; a mapping file per job; Azure only) and accepted the `require_connection` skip on 2026-12-13, all recorded in the record and written into the specs. Choices made while writing the mapping-file design, listed in PR #3 for review: the `<job id>=<connection>` line format, exact case-sensitive keys, a copy's key winning over the original job's, the error codes `connections-file`, `unknown-job` and `unknown-connection` (exit 3) in runner-plan, `connections.py check` of every mapped connection in pipeline-mode before the first job (exit 4), and pipeline-mode depending on service-connections. `shared-files` has no open questions and is Ready, as the coordinator approved.

## Known issues

1. **Only Claude Code runs the checks locally and automatically.** CI (`.github/workflows/checks.yml`, decision 0036) runs every checker and the suite on each push and pull request, but other agents and humans only find out there. Locally they must run `scripts/check-docs.sh`, `scripts/check-tests.sh --all`, `scripts/check-guards.sh`, `scripts/check-lint.sh`, `scripts/check-shell.sh`, `scripts/check-conventions.sh` and `tests/run-all.sh` themselves. A pre-commit hook would close this.
2. **Shell writes skip the per-edit hooks.** `AGENTS.md` asks for Edit and Write; the Stop hooks still catch coverage, docs and guard problems.
3. **The failure rule depends on modification times** (0021). A test edited after a failed attempt hides the next failure, and piped test runs hide their exit code.
4. **The context window size is an assumption** (0022): 1M for Claude 5 and `[1m]` models, 200k otherwise. Override it with `CI_SANDBOX_CONTEXT_WINDOW`.
5. **`check-red.sh` proves a test can fail, not that it tests the right thing.** Still read the tests.
6. **ShellCheck versions can differ between machines** (decision 0035): anything 0.10 or later passes, so a newer version may find something an older one didn't.
7. **Rules now live in several binding files** (0028): AGENTS.md, `docs/network.md`, `docs/layout.md`, architecture §4.3 and four skills. Keeping them consistent depends on the update-docs flow; `check-docs.sh` only checks links, registration and stale terms.
8. **Hooks check only the folder where the Claude Code session started** (`$CLAUDE_PROJECT_DIR`). A session started in the main checkout that edits a worktree gets no per-edit or Stop checks for the worktree, so run the checks there by hand (decision 0031), or start the session in the worktree.

## Next steps

In order, each test-first. Items that need the owner are above. Once 0054 is accepted, the build follows the waves in [docs/specs/README.md](specs/README.md): step 1 is the `shared-files` spec (wave 0), steps 2 and 3 are wave 1 and 2 specs.

1. **Build the `shared-files` spec** (Ready): decision 0033 (one file per session, no shared handoff files) and decision 0055 (`scripts/gen-registries.sh` generates the decision index, the architecture §9 table and the spec table; new records named by date and slug). In one worktree, test first:
   - `agent-sessions/README.md` (format spec), and one file per entry in `docs/session-log.md`;
   - `scripts/session.sh` (`new`, `recent` across all local branches, `check` against `main`) with bats tests; SessionStart and Stop hooks; `check-guards.sh` entries; the failure hook writes to the session file;
   - split this file into `docs/issues/<slug>.md` and `docs/awaiting/<slug>.md`; drop the progress check from `check-docs.sh`; `CLAUDE.md` stops importing progress.md;
   - delete progress.md, session-log.md and failures.md, remove the AGENTS.md transition note, and add the old names to `scripts/docs-stale-terms.txt`.
2. `docs/architecture.md` §11 step 3: the sandbox image. Write `tests/sudo-test.bats` (Docker-tagged; includes the read-only workspace copy and the default limits), then the `Dockerfile` (amd64 and arm64) and `sandbox/entrypoint.sh`. This needs Docker running (it is, on the macOS machine).
3. §11 step 4: the network boundary. Write `tests/network-test.bats`, including the SNI cases, then the proxy image (`squid-openssl`), `compose.yaml` and allowlist handling.
4. Optionally, a git pre-commit hook that runs the checks, written test-first, so other agents are covered too.
5. **After build wave 2:** rerun the agent-text eval (decision 0036) with real build tasks, amending the pre-registration for the new base and tasks first (`eval/agent-text/README.md`).
