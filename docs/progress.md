# Progress

**Last updated:** 2026-11-28 (session 5, decision 0033)

The handoff between sessions. It describes **only the present**, and is rewritten at the end of every session so it stays true (decision 0024). History goes in [session-log.md](session-log.md); failed implementation attempts go in [failures.md](failures.md).

## Current state

**Phase:** Planning is done and the tooling is in place. **No sandbox code exists yet**: no Dockerfile, proxy, Compose file, `sandbox/`, `bin/` or examples. `README.md` is the user-facing overview: it is marked as planning, shows the planned usage, and documents the build args.

| Area | State |
| --- | --- |
| Docs | `AGENTS.md` (source of truth and index, 99 of 100 lines: 0028), `docs/architecture.md` (draft design; runner rules in §4.3), `docs/network.md`, `docs/layout.md`, decision records 0001–0033 (0033 replaces this file, the session log and the failures log with per-session files; not built yet) (each explicitly Proposed, a draft, or decided and append-only: 0026), the append-only `docs/session-log.md` and `docs/failures.md` (no failed attempts yet) |
| Git | Local `main` is ahead of `origin` (https://github.com/agent-humans/ado-sandbox) and not pushed: this Mac has no GitHub sign-in. It holds `biome-lint` (0029, 0030), `worktree-workflow` (0031) and `list-vendor-folder-contents` (0032), all merged locally. Every change is made in its own worktree and branch, committed when the checks pass, and merged into local `main` when they pass (decision 0031); push only when asked |
| Package manager | pnpm at the root (decision 0029): `package.json` pins `pnpm@12.23.0` with `packageManager`, `pnpm-lock.yaml` is committed, `node_modules/` is git-ignored. No corepack. The only dependency so far is Biome |
| Lint | Biome 2.6.9 (decision 0030), configured by `biome.json`: every type it supports (JSON, YAML, JS/TS, CSS, GraphQL, HTML) except Markdown, `vendor/` excluded. `scripts/check-lint.sh` (`pnpm lint`) runs it, as does a Stop hook. Today it checks 4 JSON files |
| Tests | bats-core 1.14.0, still vendored in `vendor/bats/`; moving it to pnpm (decision 0029) isn't built yet. 9 test files, 141 tests. On macOS, with an executable copy of the vendored bats: 141 of 141 pass (session 6, in a clean clone, with `node_modules/` copied from the main checkout). Not yet run on Windows since 0029–0032 |
| Enforcement (Claude Code hooks) | Before an Edit or Write: an artifact needs a covering test. After a `.md` edit: docs check. At Stop: docs check (progress.md updated after every changed file; in git, git decides what changed, commits included: 0032), test coverage, guards, Biome lint, context window report. At SessionStart: recent failures, guard warnings. After a failed Bash command: failed green attempts are recorded |
| Skills | `update-docs`, `test-first`, `customize-toolchain`, `verify-change`. All binding and linked from `AGENTS.md`; `check-docs.sh` fails if a skill isn't linked |
| Scripts | Checkers in `scripts/`: `check-docs.sh`, `check-tests.sh`, `check-guards.sh`, `check-red.sh`, `check-lint.sh`, `doctor.sh` (now also reports node, pnpm and biome). Hook scripts in `.claude/hooks/` (decision 0027). All are artifacts, covered by tests |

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
| shellcheck | **missing** | not on PATH; `AGENTS.md` requires it for shell scripts |
| bats | ok | 1.14.0, vendored |
| node | ok | v25.2.1 (nvm4w). Node 25+ has no corepack, hence decision 0029 |
| pnpm | **missing** | install pnpm 10+ (for example `npm install -g pnpm`), then `pnpm install --frozen-lockfile` |
| biome | **missing** | comes with `pnpm install` |
| windows | note | Git Bash with cygpath; watch for path conversion and CRLF (git `core.autocrlf=true`; `.gitattributes` forces LF) |

On the macOS machine (Darwin 27.2, arm64), 2026-11-28, in the main checkout. Node, pnpm and bash 5 were installed with Homebrew this session, with the owner's approval:

| Tool | Status | Details |
| --- | --- | --- |
| bash | ok | GNU bash 5.3.20 (Homebrew, first on PATH). The system bash 3.2 can't run the scripts (`mapfile`) |
| git | ok | 2.50.1 (Apple Git-155) |
| docker | **missing** | not on PATH; no Docker Desktop, OrbStack or Colima installed |
| docker compose | **missing** | needs docker |
| python3 | ok | Python 3.14.6 |
| pyyaml | **missing** | not importable by python3 |
| shellcheck | **missing** | not on PATH |
| bats | ok | vendored, but its files aren't executable here (committed as mode 644 from Windows), so `tests/run-all.sh` and `check-red.sh` fail. Run the suite with an executable copy until bats moves to pnpm |
| node | ok | v26.13.1 (Homebrew) |
| pnpm | ok | 12.23.0 (Homebrew) |
| biome | ok | 2.6.9 (`node_modules`) |

## Awaiting the repository owner

Don't resolve these yourself (`AGENTS.md`, "Working with the repository owner").

1. **Open questions in `docs/architecture.md` §10.** The ones that block building: proxy lifetime (1), a fresh container per job (10), Windows path handling (8), and where the test runner runs (12).
2. **Decision 0014 (all jobs in one container) is Proposed.** It depends on open question 10. Under 0026 it's a draft, so it can be revised before you decide.
3. **Renaming the folder** from `ado-sandbox` to `ci-sandbox`. Claude Code keys transcripts and memory by folder path, so renaming starts fresh from Claude Code's point of view.
4. **Installing shellcheck**, which `AGENTS.md` requires, and **starting Docker**, which is needed for every sandbox test.
5. **Installing pnpm on the Windows machine** (decision 0029), then `pnpm install --frozen-lockfile`. Until then, the Biome Stop hook blocks once per turn there.
6. **Real fully built pipelines** for `examples/pipelines/`, with secrets removed (`docs/architecture.md` §11 step 1).
7. **The macOS machine's toolchain.** Docker (and which runtime: Docker Desktop, OrbStack or Colima), shellcheck and pyyaml are still missing. Should macOS be a supported dev host? If so, bash 5 from Homebrew is a requirement there.
8. **Markdown and Biome** (decision 0030). Biome 2.6 can format Markdown, but it pads table separators (`| ---------- |`) against the update-docs `| --- |` rule, and it would rewrite append-only decision records. Markdown is excluded for now. Keep it excluded, or change the table rule and exclude only `docs/decisions/`?
9. **YAML fixtures and Biome.** Biome formats YAML, so real ADO-generated pipelines in `examples/pipelines/` and `tests/fixtures/` would have to match Biome's formatting. Should those folders be excluded, so the fixtures stay exactly as ADO produced them?
10. **The other shared registries** (decision 0033, consequences). The decision index (`docs/decisions/README.md`), the architecture §9 summary table and sequential decision numbers are edited by every branch that adds a decision; 0032 had to be renumbered from 0029, and 0033 was picked after a collision. Options: generate the index and table from the records, and name new records by date and slug instead of a number, or assign the number when merging.

## Known issues

1. **Only Claude Code runs the checks automatically.** Other agents and humans must run `scripts/check-docs.sh`, `scripts/check-tests.sh --all`, `scripts/check-guards.sh`, `scripts/check-lint.sh` and `tests/run-all.sh` themselves. A pre-commit hook would close this.
2. **Shell writes skip the per-edit hooks.** `AGENTS.md` asks for Edit and Write; the Stop hooks still catch coverage, docs and guard problems.
3. **The failure rule depends on modification times** (0021). A test edited after a failed attempt hides the next failure, and piped test runs hide their exit code.
4. **The context window size is an assumption** (0022): 1M for Claude 5 and `[1m]` models, 200k otherwise. Override it with `CI_SANDBOX_CONTEXT_WINDOW`.
5. **`check-red.sh` proves a test can fail, not that it tests the right thing.** Still read the tests.
6. **The scripts haven't been linted,** because shellcheck isn't installed on either machine.
7. **Rules now live in several binding files** (0028): AGENTS.md, `docs/network.md`, `docs/layout.md`, architecture §4.3 and four skills. Keeping them consistent depends on the update-docs flow; `check-docs.sh` only checks links, registration and stale terms.
8. **The docs and the code disagree on how bats is installed** until the pnpm move is built. The docs state the pnpm target and mark `vendor/bats/` as the transition.
9. **The vendored bats isn't executable on macOS or Linux.** Its files are committed as mode 644. On macOS, `tests/run-all.sh` fails with "Permission denied", `check-red.sh` reports every test as red, and one doctor test fails. The pnpm move fixes it.
10. **Hooks check only the folder where the Claude Code session started** (`$CLAUDE_PROJECT_DIR`). A session started in the main checkout that edits a worktree gets no per-edit or Stop checks for the worktree, so run the checks there by hand (decision 0031), or start the session in the worktree.

## Next steps

In order, each test-first. Items that need the owner are above.

1. **Move bats to pnpm** (decision 0029). pnpm, `package.json`, the lockfile, the git-ignored `node_modules/`, doctor's node and pnpm lines, and `check-docs.sh`'s `node_modules/` exemption are done. Still to do:
   - add bats, bats-support, bats-assert and bats-file as exact-pinned devDependencies (`pnpm add -D -E`; check each is on npm at the pinned version);
   - `run-all.sh` and `common.bash` load them from `node_modules`, and fail with a "run pnpm install" message when it's missing;
   - update `check-red.sh`, `check-guards.sh` (its required `vendor/bats` file) and doctor's bats line, and check that the shims work in Git Bash;
   - delete `vendor/bats/`, remove the transition notes, and add `vendor/bats` to `scripts/docs-stale-terms.txt`.
2. **Build decision 0033: one file per session, no shared handoff files.** In one worktree, test first:
   - `agent-sessions/README.md` (format spec), and one file per entry in `docs/session-log.md`;
   - `scripts/session.sh` (`new`, `recent` across all local branches, `check` against `main`) with bats tests; SessionStart and Stop hooks; `check-guards.sh` entries; the failure hook writes to the session file;
   - split this file into `docs/issues/<slug>.md` and `docs/awaiting/<slug>.md`; drop the progress check from `check-docs.sh`; `CLAUDE.md` stops importing progress.md;
   - delete progress.md, session-log.md and failures.md, remove the AGENTS.md transition note, and add the old names to `scripts/docs-stale-terms.txt`.
3. `docs/architecture.md` §11 step 3: the sandbox image. Write `tests/sudo-test.bats` (Docker-tagged), then the `Dockerfile` and `sandbox/entrypoint.sh`. This needs Docker running.
4. §11 step 4: the network boundary. Write `tests/network-test.bats`, then the proxy image, `compose.yaml` and allowlist handling.
5. Optionally, a git pre-commit hook that runs the checks, written test-first, so other agents are covered too.
