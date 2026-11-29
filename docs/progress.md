# Progress

**Last updated:** 2026-11-28

The handoff between sessions. It describes **only the present**, and is rewritten at the end of every session so it stays true (decision 0024). History goes in [session-log.md](session-log.md); failed implementation attempts go in [failures.md](failures.md).

## Current state

**Phase:** Planning is done and the tooling is in place. **No sandbox code exists yet**: no Dockerfile, proxy, Compose file, `sandbox/`, `bin/` or examples. `.vscode/settings.json` highlights `*.bats` as shell. `README.md` is the user-facing overview: it is marked as planning, shows the planned usage, and documents the build args.

| Area | State |
| --- | --- |
| Docs | `AGENTS.md` (source of truth and index, 95 of 100 lines: 0028), `docs/architecture.md` (draft design; runner rules in §4.3), `docs/network.md`, `docs/layout.md`, decision records 0001–0030 (each explicitly Proposed, a draft, or decided and append-only: 0026), the append-only `docs/session-log.md` and `docs/failures.md` (three entries, each explained by a `Lesson:` line; no real failed attempts yet) |
| Git | `main` is pushed to `origin` (https://github.com/agent-humans/ado-sandbox). Changes are made on branches in Orca worktrees. Commit at the end of each change, once all checks pass; push only when asked |
| Tests | bats-core 1.14.0 and its libraries installed with pnpm from bats-core GitHub tags (decision 0030): `package.json`, `pnpm-lock.yaml` (commits match the old vendored copy), git-ignored `node_modules/`. Install with `pnpm install --frozen-lockfile`. The old vendored path and the old pnpm installer are listed in `scripts/docs-stale-terms.txt`. 9 test files, 127 tests, all passing on macOS (with the GNU shims in known issue 9). `scripts/check-red.sh --all` proves every test fails without its artifacts, and refuses to run when bats can't start |
| Enforcement (Claude Code hooks) | Before an Edit or Write: an artifact needs a covering test. After a `.md` edit: docs check. At Stop: docs check (progress.md newer than every file git reports as changed: 0029), test coverage, guards, context window report. At SessionStart: recent failures, guard warnings. After a failed Bash command: failed green attempts are recorded |
| Skills | `update-docs`, `test-first`, `customize-toolchain`, `verify-change`. All binding and linked from `AGENTS.md`; `check-docs.sh` fails if a skill isn't linked |
| Scripts | Checkers in `scripts/`: `check-docs.sh`, `check-tests.sh`, `check-guards.sh`, `check-red.sh`, `doctor.sh`. Hook scripts in `.claude/hooks/` (decision 0027): docs, tests, failure, context. All are artifacts, covered by tests, as are `package.json` and `pnpm-lock.yaml` |

## Environment

From `bash scripts/doctor.sh --markdown`, on the owner's Windows machine (Git Bash), before `doctor.sh` reported node and pnpm:

| Tool | Status | Details |
| --- | --- | --- |
| bash | ok | GNU bash 5.2.37 (msys) |
| git | ok | 2.50.0.windows.2 |
| docker | ok | Docker 24.0.7; **daemon NOT running** at last check |
| docker compose | ok | v2.23.3-desktop.2 |
| python3 | ok | Python 3.12.4 |
| pyyaml | ok | 6.0.3 |
| shellcheck | **missing** | not on PATH; `AGENTS.md` requires it for shell scripts |
| node | ok | v25.2.1 (nvm4w) |
| pnpm | **missing** | not on PATH; install it by itself, at the version in `package.json` (decision 0030) |
| bats | **missing** | until `pnpm install --frozen-lockfile` runs there |
| windows | note | Git Bash with cygpath; watch for path conversion and CRLF (git `core.autocrlf=true`; `.gitattributes` forces LF) |

On the owner's macOS machine (Orca worktrees), 2026-11-28: bash 5.3.20, git 2.50.1, Python 3.14.6, shellcheck, node v26.13.1, pnpm 12.23.0 and bats 1.14.0 (node_modules) are present; docker, docker compose and pyyaml are missing; `touch` and `sed` are BSD (no GNU coreutils).

## Awaiting the repository owner

Don't resolve these yourself (`AGENTS.md`, "Working with the repository owner").

1. **Open questions in `docs/architecture.md` §10.** The ones that block building: proxy lifetime (1), a fresh container per job (10), Windows path handling (8), and where the test runner runs (12).
2. **Decision 0014 (all jobs in one container) is Proposed.** It depends on open question 10. Under 0026 it's a draft, so it can be revised before you decide.
3. **Renaming the folder** from `ado-sandbox` to `ci-sandbox`. Claude Code keys transcripts and memory by folder path, so renaming starts fresh from Claude Code's point of view.
4. **On Windows:** install shellcheck and pnpm 12.23.0, run `pnpm install --frozen-lockfile`, and start Docker. Then run `tests/run-all.sh` and `scripts/check-red.sh --all` there, to check pnpm's bin shim and `check-red.sh`'s `node_modules` link in Git Bash (decision 0030).
5. **Real fully built pipelines** for `examples/pipelines/`, with secrets removed (`docs/architecture.md` §11 step 1).

## Known issues

1. **Only Claude Code runs the checks automatically.** Other agents and humans must run `scripts/check-docs.sh`, `scripts/check-tests.sh --all`, `scripts/check-guards.sh` and `tests/run-all.sh` themselves. A pre-commit hook would close this.
2. **Shell writes skip the per-edit hooks.** `AGENTS.md` asks for Edit and Write; the Stop hooks still catch coverage, docs and guard problems.
3. **The failure rule depends on modification times** (0021). A test edited after a failed attempt hides the next failure, and piped test runs hide their exit code. It also misfires after a fresh checkout (two false entries on 2026-11-29, marked with a `Lesson:` line). The docs check had the same weakness until 0029.
4. **The context window size is an assumption** (0022): 1M for Claude 5 and `[1m]` models, 200k otherwise. Override it with `CI_SANDBOX_CONTEXT_WINDOW`.
5. **`check-red.sh` proves a test can fail, not that it tests the right thing.** Still read the tests.
6. **Linting is partial.** shellcheck isn't installed on Windows. On macOS, the scripts changed on 2026-11-28 are clean, except two older findings in `scripts/check-docs.sh`: SC2016 (line 99, intended) and SC2034 (`added` unused in check 6).
7. **Rules now live in several binding files** (0028): AGENTS.md, `docs/network.md`, `docs/layout.md`, architecture §4.3 and four skills. Keeping them consistent depends on the update-docs flow; `check-docs.sh` only checks links, registration and stale terms.
8. **pnpm's version isn't enforced** (0030). `doctor.sh` notes a difference from `packageManager`. pnpm 12 also writes a section to `pnpm-lock.yaml` that pins pnpm itself, so a different pnpm may try to fetch 12.23.0 from the npm registry.
9. **The tests need GNU `touch -d` and `sed -i`,** so on macOS many fail as committed. Workaround: small `touch`/`sed` shims on PATH, kept outside the repo.

## Next steps

In order, each test-first. Items that need the owner are above.

1. Make the tests portable to macOS (known issue 9): replace GNU `touch -d` and `sed -i` in the tests with portable forms.
2. `docs/architecture.md` §11 step 3: the sandbox image. Write `tests/sudo-test.bats` (Docker-tagged), then the `Dockerfile` and `sandbox/entrypoint.sh`. This needs Docker running.
3. §11 step 4: the network boundary. Write `tests/network-test.bats`, then the proxy image, `compose.yaml` and allowlist handling.
4. Optionally, a git pre-commit hook that runs the checks, written test-first, so other agents are covered too.
