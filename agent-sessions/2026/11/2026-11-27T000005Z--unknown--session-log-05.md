---
branch: unknown
worktree: unknown
base: unknown
head: unknown
agent: unknown
machine: unknown
status: merged
decisions: []
session: session-log-05
---

## Goal

Migrated from `docs/session-log.md` (decision 0033), entry 5 of 29:

### 2026-11-27: Planning session 1 (test presence enforcement)

## Done

- Recorded decision 0017. Added `scripts/check-tests.sh`, `scripts/hooks/tests-hook.sh`, `tests/artifact-paths.txt` and `tests/lib/assert.sh`. Added a PreToolUse hook, and a second Stop hook, in `.claude/settings.json`.
- Built test-first: `tests/test_check_tests.sh` failed 18/18 first (the scripts didn't exist).
  - The first run after implementing was 16/18. The test caught a real bug: `Covers:` globs were expanded against files on disk. The other failure was a fixture mistake in the test.
  - Now 18/18 green.
- Saw the PreToolUse hook block a live attempt to write an uncovered `Dockerfile`.
- Updated `AGENTS.md` (enforcement in "Test first", layout, verification step 8) and the test-first skill (`Covers:` lines, don't get around the check).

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
