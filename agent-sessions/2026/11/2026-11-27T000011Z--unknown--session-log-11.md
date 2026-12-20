---
branch: unknown
worktree: unknown
base: unknown
head: unknown
agent: unknown
machine: unknown
status: merged
decisions: []
session: session-log-11
---

## Goal

Migrated from `docs/session-log.md` (decision 0033), entry 11 of 29:

### 2026-11-27: Planning session 1 (session-start hardening)

## Done

- Reviewed the repo for gaps that would degrade quality when a new session starts without context. The owner approved all 12 fixes.
- **Baseline.** Reset `docs/failures.md` to its header (owner approved; the 2 old-scope entries are gone). Added `.gitignore`, ran `git init`, and made baseline commit `cc302aa`.
- **bats.** Vendored bats-core v1.14.0, bats-support v0.3.0, bats-assert v2.2.4 and bats-file v0.4.0 into `vendor/bats/` (owner approved the download; commits are in `VERSIONS`). Added `tests/helpers/common.bash` and `tests/run-all.sh`.
  - A probe caught a bug in the first `common.bash`: `git rev-parse` returns a `C:/` path on Windows. It now walks up to `AGENTS.md`.
- **Ported the three plain Bash tests to bats**, and added the requirement that only `*-test.bats` counts: red 9/24 for check-tests and red 1/16 for the failure hook, then green. Restricted `check-tests.sh` and `failure-hook.sh` to `.bats`, and deleted the old tests and `tests/lib/`.
- **New tests for the docs tooling.**
  - `check-docs-test.bats`: red 4/15 on the new rules. progress.md must be newer than any changed file, and the session log, failures log and vendor folder are exempt. Then green.
  - `docs-hook-test.bats`: 9/9.
- **New scripts, test-first** (each red, then green):
  - `check-guards.sh`: hooks, artifact patterns and enforcement files.
  - `check-red.sh`: proves a test fails without its artifacts.
  - `doctor.sh`: environment report. Two bugs in its test fixed first: an invalid regex, and copied Windows executables in an empty PATH.
- **Switched on:** `scripts/*` and `.claude/settings.json` are artifacts; guard hooks at Stop and SessionStart. `check-red.sh --all`: all 8 test files proven red. Suite: 97/97.
- **Docs.**
  - Session log moved here from progress.md, which now holds only the present, with Environment and "Awaiting the repository owner" sections.
  - `AGENTS.md` got "Working with the repository owner", guard and red-proof rules, and an updated layout.
  - Skills, architecture §4.5 and §11, and the stale terms updated. Decision records 0023 and 0024.
- **Shell writes this session** (before the Edit/Write rule existed): several doc and script edits were made with Python or `sed` through Bash, including the `AGENTS.md` update in this session. From this entry on, use Edit and Write.

## Verified and not verified

Not recorded separately in the session log. See Done.

## Failed attempts

None recorded in this entry.

## Learned

See Done.

## Handoff

None: migrated from the session log, whose entries had no handoff of their own.

## Shell writes

See Done; none recorded otherwise.
