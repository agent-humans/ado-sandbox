---
branch: unknown
worktree: unknown
base: unknown
head: unknown
agent: unknown
machine: unknown
status: merged
decisions: []
session: session-log-09
---

## Goal

Migrated from `docs/session-log.md` (decision 0033), entry 9 of 29:

### 2026-11-27: Planning session 1 (failure log rescoped)

## Done

- The repository owner clarified that `docs/failures.md` is for failures to implement something, not every failed command. Recorded decision 0021, which supersedes 0020.
- Test-first: rewrote `tests/failure-hook-test.sh` (red 12/30 against the old recorder) and changed 2 cases in `tests/check-tests-test.sh` to "blocks are not recorded" (red 2/27). Rewrote `failure-hook.sh`, removed block recording from both hooks, and dropped the StopFailure hook.
  - 29/30 on the first run. The test caught a real bug: JSON unescaping turned `	` in Windows paths (like `	ests`) into a tab. Fixed; now 30/30 and 27/27.
- Confirmed live: a failing `ls` is no longer recorded. Appended a scope marker to failures.md; the 2 older entries stay, because the file is append-only.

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
