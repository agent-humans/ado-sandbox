# Progress

**Last updated:** 2026-11-27

The handoff between sessions. It describes **only the present**, and is rewritten at the end of every session so it stays true (decision 0024). History goes in [session-log.md](session-log.md); failed implementation attempts go in [failures.md](failures.md).

## Current state

**Phase:** Planning is done and the tooling is in place. **No sandbox code exists yet**: no Dockerfile, proxy, Compose file, `sandbox/`, `bin/` or examples.

| Area | State |
| --- | --- |
| Docs | `AGENTS.md` (source of truth, under 500 lines), `docs/architecture.md` (draft design), decision records 0001–0024, the append-only `docs/session-log.md` and `docs/failures.md` (empty: no failed attempts yet) |
| Git | Under git since 2026-11-27. Commit at the end of each change, once all checks pass |
| Tests | bats-core 1.14.0, vendored in `vendor/bats/`. 8 test files, 97 tests, all passing. `scripts/check-red.sh --all` proves every test fails without its artifacts |
| Enforcement (Claude Code hooks) | Before an Edit or Write: an artifact needs a covering test. After a `.md` edit: docs check. At Stop: docs check (progress.md newer than every changed file), test coverage, guards, context window report. At SessionStart: recent failures, guard warnings. After a failed Bash command: failed green attempts are recorded |
| Scripts | `check-docs.sh`, `check-tests.sh`, `check-guards.sh`, `check-red.sh`, `doctor.sh`, and `hooks/` (docs, tests, failure, context). All are artifacts, covered by tests |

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
| bats | ok | 1.14.0, vendored |
| windows | note | Git Bash with cygpath; watch for path conversion and CRLF (git `core.autocrlf=true`; `.gitattributes` forces LF) |

## Awaiting the repository owner

Don't resolve these yourself (`AGENTS.md`, "Working with the repository owner").

1. **Open questions in `docs/architecture.md` §10.** The ones that block building: proxy lifetime (1), a fresh container per job (10), Windows path handling (8), and where the test runner runs (13).
2. **Decision 0014 (all jobs in one container) is Proposed.** It depends on open question 10.
3. **Renaming the folder** from `ado-sandbox` to `ci-sandbox`. Claude Code keys transcripts and memory by folder path, so renaming starts fresh from Claude Code's point of view.
4. **Installing shellcheck**, which `AGENTS.md` requires, and **starting Docker**, which is needed for every sandbox test.
5. **Real fully built pipelines** for `examples/pipelines/`, with secrets removed (`docs/architecture.md` §11 step 1).

## Known issues

1. **Only Claude Code runs the checks automatically.** Other agents and humans must run `scripts/check-docs.sh`, `scripts/check-tests.sh --all`, `scripts/check-guards.sh` and `tests/run-all.sh` themselves. A pre-commit hook would close this.
2. **Shell writes skip the per-edit hooks.** `AGENTS.md` asks for Edit and Write; the Stop hooks still catch coverage, docs and guard problems.
3. **The failure rule depends on modification times** (0021). A test edited after a failed attempt hides the next failure, and piped test runs hide their exit code.
4. **The context window size is an assumption** (0022): 1M for Claude 5 and `[1m]` models, 200k otherwise. Override it with `CI_SANDBOX_CONTEXT_WINDOW`.
5. **`check-red.sh` proves a test can fail, not that it tests the right thing.** Still read the tests.
6. **The scripts haven't been linted,** because shellcheck isn't installed.

## Next steps

In order, each test-first. Items that need the owner are above.

1. `docs/architecture.md` §11 step 3: the sandbox image. Write `tests/sudo-test.bats` (Docker-tagged), then the `Dockerfile` and `sandbox/entrypoint.sh`. This needs Docker running.
2. §11 step 4: the network boundary. Write `tests/network-test.bats`, then the proxy image, `compose.yaml` and allowlist handling.
3. Optionally, a git pre-commit hook that runs the checks, written test-first, so other agents are covered too.
