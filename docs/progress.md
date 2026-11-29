# Progress

**Last updated:** 2026-11-28

The handoff between sessions. It describes **only the present**, and is rewritten at the end of every session so it stays true (decision 0024). History goes in [session-log.md](session-log.md); failed implementation attempts go in [failures.md](failures.md).

## Current state

**Phase:** Planning is done and the tooling is in place. **No sandbox code exists yet**: no Dockerfile, proxy, Compose file, `sandbox/`, `bin/` or examples. `.vscode/settings.json` highlights `*.bats` as shell. `README.md` is the user-facing overview: it is marked as planning, shows the planned usage, and documents the build args.

| Area | State |
| --- | --- |
| Docs | `AGENTS.md` (source of truth and index, 95 of 100 lines: 0028), `docs/architecture.md` (draft design; runner rules in §4.3), `docs/network.md`, `docs/layout.md`, decision records 0001–0029 (each explicitly Proposed, a draft, or decided and append-only: 0026), the append-only `docs/session-log.md` and `docs/failures.md` (two false entries, explained by a `Lesson:` line; no real failed attempts yet) |
| Git | Branch `main`, pushed to `origin` (https://github.com/agent-humans/ado-sandbox), merged with that repository's initial commit (MIT `LICENSE`, a two-line `README.md`). Commit at the end of each change, once all checks pass; push only when asked |
| Tests | bats-core 1.14.0, still vendored in `vendor/bats/`. Decision 0025 moves it to pnpm, which isn't built yet. 8 test files, 114 tests, all passing (on macOS, only with the workarounds in known issue 9). `scripts/check-red.sh --all` proves every test fails without its artifacts |
| Enforcement (Claude Code hooks) | Before an Edit or Write: an artifact needs a covering test. After a `.md` edit: docs check. At Stop: docs check (progress.md newer than every file git reports as changed: 0029), test coverage, guards, context window report. At SessionStart: recent failures, guard warnings. After a failed Bash command: failed green attempts are recorded |
| Skills | `update-docs`, `test-first`, `customize-toolchain`, `verify-change`. All binding and linked from `AGENTS.md`; `check-docs.sh` fails if a skill isn't linked |
| Scripts | Checkers in `scripts/`: `check-docs.sh`, `check-tests.sh`, `check-guards.sh`, `check-red.sh`, `doctor.sh`. Hook scripts in `.claude/hooks/` (decision 0027): docs, tests, failure, context. All are artifacts, covered by tests |

## Environment

From `bash scripts/doctor.sh --markdown`, on the owner's Windows machine (Git Bash):

| Tool | Status | Details |
| --- | --- | --- |
| bash | ok | GNU bash 5.2.37 (msys) |
| git | ok | 2.50.0.windows.2 |
| docker | ok | Docker 24.0.7; **daemon NOT running** at last check |
| docker compose | ok | v2.23.3-desktop.2 |
| python3 | ok | Python 3.12.4 |
| pyyaml | ok | 6.0.3 |
| shellcheck | **missing** | not on PATH; `AGENTS.md` requires it for shell scripts |
| bats | ok | 1.14.0, vendored (moving to pnpm, decision 0025) |
| node | ok | v25.2.1 (nvm4w); not yet reported by `doctor.sh` |
| pnpm | **missing** | not on PATH; decision 0025 enables it with `corepack enable` |
| windows | note | Git Bash with cygpath; watch for path conversion and CRLF (git `core.autocrlf=true`; `.gitattributes` forces LF) |

The owner also works on macOS, in Orca worktrees. There, on 2026-11-28: bash 5.3.20, git 2.50.1, Python 3.14.6 and shellcheck are present; docker, docker compose and pyyaml are missing; BSD `touch` and `sed` (no GNU coreutils).

## Awaiting the repository owner

Don't resolve these yourself (`AGENTS.md`, "Working with the repository owner").

1. **Open questions in `docs/architecture.md` §10.** The ones that block building: proxy lifetime (1), a fresh container per job (10), Windows path handling (8), and where the test runner runs (12).
2. **Decision 0014 (all jobs in one container) is Proposed.** It depends on open question 10. Under 0026 it's a draft, so it can be revised before you decide.
3. **Renaming the folder** from `ado-sandbox` to `ci-sandbox`. Claude Code keys transcripts and memory by folder path, so renaming starts fresh from Claude Code's point of view.
4. **Installing shellcheck**, which `AGENTS.md` requires, and **starting Docker**, which is needed for every sandbox test.
5. **Approving the pnpm downloads** for decision 0025: `corepack enable` (fetches pnpm) and `pnpm install` (fetches bats and its libraries from the npm registry).
6. **Real fully built pipelines** for `examples/pipelines/`, with secrets removed (`docs/architecture.md` §11 step 1).

## Known issues

1. **Only Claude Code runs the checks automatically.** Other agents and humans must run `scripts/check-docs.sh`, `scripts/check-tests.sh --all`, `scripts/check-guards.sh` and `tests/run-all.sh` themselves. A pre-commit hook would close this.
2. **Shell writes skip the per-edit hooks.** `AGENTS.md` asks for Edit and Write; the Stop hooks still catch coverage, docs and guard problems.
3. **The failure rule depends on modification times** (0021). A test edited after a failed attempt hides the next failure, and piped test runs hide their exit code. The docs check had the same weakness until 0029; the failure rule does misfire after a fresh checkout (two false entries on 2026-11-29, marked with a `Lesson:` line).
4. **The context window size is an assumption** (0022): 1M for Claude 5 and `[1m]` models, 200k otherwise. Override it with `CI_SANDBOX_CONTEXT_WINDOW`.
5. **`check-red.sh` proves a test can fail, not that it tests the right thing.** Still read the tests.
6. **The scripts haven't been linted,** because shellcheck isn't installed on Windows. On macOS, `scripts/check-docs.sh` has two older findings: SC2016 (line 99, intended) and SC2034 (`added` unused in check 6).
7. **Rules now live in several binding files** (0028): AGENTS.md, `docs/network.md`, `docs/layout.md`, architecture §4.3 and four skills. Keeping them consistent depends on the update-docs flow; `check-docs.sh` only checks links, registration and stale terms.
8. **The docs and the code disagree on how bats is installed** until decision 0025 is built. The docs state the pnpm target and mark `vendor/bats/` as the transition.
9. **The tests don't run as committed on macOS (or Linux).** Committed from Windows, `vendor/bats/bats-core/bin/bats`, its `libexec/` files and `tests/run-all.sh` lack the executable bit (mode 100644), so `tests/run-all.sh` fails with "Permission denied". Worse, `scripts/check-red.sh` then reports every test as "red OK", because bats can't start. The tests also use GNU `touch -d` and `sed -i`. Workaround used: an executable copy of bats, and `touch`/`sed` shims, both outside the repo. The move to pnpm (next step 1) fixes the bats part; the GNU forms need their own fix.

## Next steps

In order, each test-first. Items that need the owner are above.

1. **Move bats to pnpm** (decision 0025), test first, once the owner approves the downloads:
   - tests that require `package.json` (with `packageManager`), `pnpm-lock.yaml` and a git-ignored `node_modules/`;
   - `run-all.sh` and `common.bash` load bats from `node_modules`, and fail with a "run pnpm install" message when it's missing;
   - update `check-red.sh`, `check-guards.sh`, `doctor.sh` (report node and pnpm), and `check-docs.sh`'s `vendor/` exemption;
   - check that each library is on npm at the pinned version, and that the shims work in Git Bash;
   - delete `vendor/bats/`, remove the transition notes, and add `vendor/bats` to `scripts/docs-stale-terms.txt`.
2. `docs/architecture.md` §11 step 3: the sandbox image. Write `tests/sudo-test.bats` (Docker-tagged), then the `Dockerfile` and `sandbox/entrypoint.sh`. This needs Docker running.
3. §11 step 4: the network boundary. Write `tests/network-test.bats`, then the proxy image, `compose.yaml` and allowlist handling.
4. Optionally, a git pre-commit hook that runs the checks, written test-first, so other agents are covered too.
5. Make the tests run on macOS as committed (known issue 9): replace GNU `touch -d` and `sed -i` in the tests with portable forms. Also make `check-red.sh` fail loudly when bats can't start, instead of counting that as red.
