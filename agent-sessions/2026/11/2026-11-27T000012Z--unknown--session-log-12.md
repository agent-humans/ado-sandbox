---
branch: unknown
worktree: unknown
base: unknown
head: unknown
agent: unknown
machine: unknown
status: merged
decisions: []
session: session-log-12
---

## Goal

Migrated from `docs/session-log.md` (decision 0033), entry 12 of 29:

### 2026-11-27: Planning session 2 (bats through pnpm)

## Done

- The owner said vendoring bats was wrong: it should be installed with pnpm. The owner chose corepack to provide pnpm, deleting `vendor/bats/` (no fallback), and a **docs-only** session.
- Decision record 0025 supersedes 0019. bats and its libraries become pnpm `devDependencies`, pinned by `pnpm-lock.yaml`, with pnpm pinned through `packageManager` and corepack. Everything else from 0019 stays.
- Updated `AGENTS.md` (layout, Test first, Conventions; 343 lines), architecture §4.5, §9 and §11, the test-first skill, the decisions index and progress.md. The docs mark `vendor/bats/` as the transition until the move is built.
- `vendor/bats` isn't in the stale terms yet, because the transition notes still name it. Add it when the vendor folder is deleted.
- Fixed a wrong reference in progress.md: the test-runner open question is §10 item 12, not 13.
- Found during a check: node v25.2.1 is installed, and pnpm isn't.
- No shell writes.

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
