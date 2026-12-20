---
branch: unknown
worktree: unknown
base: unknown
head: unknown
agent: unknown
machine: unknown
status: merged
decisions: []
session: session-log-02
---

## Goal

Migrated from `docs/session-log.md` (decision 0033), entry 2 of 29:

### 2026-11-27: Planning session 1 (continued)

## Done

- Brought `AGENTS.md` in line with decisions 0011 and 0012:
  - added the `pipeline` mode and renamed the runner to `run-pipeline.py`;
  - added hard requirement 6, bash steps only;
  - replaced "YAML steps support" with a short "Pipeline support" section that links to `docs/architecture.md` §4.3;
  - switched the test to `test_pipeline.sh`;
  - added "Things not to do" entries against tasks, shims, skip flags and template expansion.
- `docs/architecture.md` now says `AGENTS.md` wins when the two disagree, instead of "fix whichever is wrong".
- Tagged bare code fences as `text` in `AGENTS.md` and `docs/architecture.md`, for markdownlint.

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
