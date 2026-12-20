---
branch: unknown
worktree: unknown
base: unknown
head: unknown
agent: unknown
machine: unknown
status: merged
decisions: []
session: session-log-07
---

## Goal

Migrated from `docs/session-log.md` (decision 0033), entry 7 of 29:

### 2026-11-27: Planning session 1 (bats-core)

## Done

- The repository owner chose bats-core as the test language. Recorded decision 0019, which supersedes 0018. Test files are `<name>-test.bats`; the libraries are vendored in `vendor/bats/`; tests run on the host; Docker tests are tagged; the runner is tested through `--plan`, with no Python unit tests.
- Added `docs/architecture.md` §4.5 "Test suite" (layout, an example test, conventions, where tests run, testing the runner), the `--plan` flag in §4.3, harness step 2 in §11, 0019 in §9, and an open question on where the test runner runs.
- Updated `AGENTS.md` (layout, "Test first", verification, conventions), the test-first skill, and the stale terms. The code isn't changed yet: vendoring bats and porting the test is next step 4.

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
