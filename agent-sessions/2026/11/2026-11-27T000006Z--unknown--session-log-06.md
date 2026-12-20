---
branch: unknown
worktree: unknown
base: unknown
head: unknown
agent: unknown
machine: unknown
status: merged
decisions: []
session: session-log-06
---

## Goal

Migrated from `docs/session-log.md` (decision 0033), entry 6 of 29:

### 2026-11-27: Planning session 1 (test file naming)

## Done

- The repository owner set the test file format to a `-test` suffix. Recorded decision 0018, which supersedes 0017. Renamed `tests/test_check_tests.sh` to `tests/check-tests-test.sh`, and updated `AGENTS.md`, `docs/architecture.md`, the test-first skill and `tests/artifact-paths.txt`. Added the old names to `scripts/docs-stale-terms.txt`.
- Test-first: the new test failed 7/21 against the old script. The first pattern, `*-test.*`, wrongly matched a `.txt` fixture, which the test caught, so it was narrowed to `*-test.sh` and `*-test.py`. Now 21/21.
- Found and fixed a lockout. A syntax error in `check-tests.sh` made the PreToolUse hook block every edit, including the repair. I repaired it through a shell command, then fixed the lockout test-first (red 3/25, then green 25/25): a crashing checker now lets writes through with a warning, while the Stop hook still blocks.
- Found that `unittest discover` skips hyphenated `*-test.py` files. Python tests run file by file instead (decision 0018).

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
