---
branch: unknown
worktree: unknown
base: unknown
head: unknown
agent: unknown
machine: unknown
status: merged
decisions: []
session: session-log-08
---

## Goal

Migrated from `docs/session-log.md` (decision 0033), entry 8 of 29:

### 2026-11-27: Planning session 1 (failure log)

## Done

- Recorded decision 0020: every failure is appended to `docs/failures.md`.
- Test-first: `tests/failure-hook-test.sh` failed 18/19 first (the recorder didn't exist). The first implementation passed 17/19: the test caught header bullets being counted as entries. Now 19/19.
- Added recording to `tests-hook.sh`, test-first: `check-tests-test.sh` was red on the 2 new cases, then green at 27/27. Added recording to `docs-hook.sh`, which is untested.
- Added PostToolUseFailure, StopFailure and SessionStart hooks. Made `check-docs.sh` treat failures.md as history.
- Confirmed live: a failing `ls` was recorded. A Lesson line marks it as a probe.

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
