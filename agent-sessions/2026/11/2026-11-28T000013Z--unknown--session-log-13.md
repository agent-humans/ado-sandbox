---
branch: unknown
worktree: unknown
base: unknown
head: unknown
agent: unknown
machine: unknown
status: merged
decisions: []
session: session-log-13
---

## Goal

Migrated from `docs/session-log.md` (decision 0033), entry 13 of 29:

### 2026-11-28: Session 3 (Proposed vs decided records; hooks in .claude/hooks)

## Done

- **Decision records.** The owner asked for explicitly Proposed and Accepted records. Decision 0026 supersedes 0001:
  - every record ends in an explicit status;
  - Proposed records are drafts that may be revised;
  - decided records are append-only from the commit that records them;
  - no record is deleted.
- Test-first: 7 new cases in `check-docs-test.bats`, red 4/22, then green 22/22 after `check-docs.sh` learned `last_status` (the status at `HEAD` decides whether edits are allowed) and the explicit-status check. `check-red.sh` proves the test red. The real repository's 26 records all pass.
- Updated `AGENTS.md`, the decisions README (rules renumbered 1–10), the update-docs skill, architecture §9 and progress.md.
- **Hooks.** The owner chose the `.claude/hooks/` convention. Decision 0027 moves the four hook scripts there; the checkers stay in `scripts/`. `.claude/hooks/*` is a new required artifact pattern.
- Test-first: pointed 5 test files and `tests/helpers/docs.bash` at the new path, and added 3 guard tests (pattern, old path, missing script) plus a failures.md header test. Red: 45, then 1 for the header. Green 108/108 after the move and the `settings.json`, `check-guards.sh` and header updates. `check-red.sh --all`: all 8 files red without their artifacts.
- Docs: `AGENTS.md`, architecture (failure log row, §9), the test-first skill and progress.md. `scripts/hooks/` added to the stale terms. History keeps the old path.
- **Shell write:** `git mv scripts/hooks .claude/hooks`, because Edit and Write can't move files and keep their git history. The contents didn't change in the move; the later edits went through Edit.
- **AGENTS.md from 349 to 95 lines.** The owner asked for under 100 with nothing lost. Decision 0028 supersedes 0013.
  - Kept in AGENTS.md: purpose, a doc and skill index, the session rules plus four always-apply rules, working with the owner, the hard requirements and "things not to do" in full, and the conventions.
  - Moved: Network allowlist to the new `docs/network.md`; Expected layout to the new `docs/layout.md`; Pipeline support into architecture §4.3 ("Runner rules"); Test first, its enforcement and failure recording into the test-first skill; the Documentation rules (session, decision records, checks, hooks, line limit) into the update-docs skill; Toolchain and runtime installs into the new `customize-toolchain` skill; Verifying changes into the new `verify-change` skill.
  - Nothing-lost check against a snapshot: all 291 backticked terms and bold phrases were found except 3, all accounted for ("Primary goal" is now lower-case; the docs-flow rule is reworded and is word for word in update-docs; 500 lines became 100). The 37 old lines that weren't found word for word were reviewed by hand: they are rewritten link paths, merged Purpose bullets, or "described below" pointers.
- Test-first: `check-docs-test.bats` got the limit test changed to 100, a 100-line boundary test, and "a skill not linked from AGENTS.md fails". Red 2/24, then green 24/24 after `LIMIT=100` and the skill-link check. `500 lines` added to the stale terms, which then caught progress.md.
- **Pushed to GitHub** at the owner's request: https://github.com/agent-humans/ado-sandbox. That repository already had an unrelated "Initial commit" (MIT `LICENSE`, placeholder `README.md`). I merged it with `--allow-unrelated-histories` rather than force-pushing over it, and renamed the local branch `master` to `main` to match. `gh` isn't installed, so the push used plain git.
- Synced with GitHub (nothing new upstream). Replaced the placeholder `README.md` with a user-facing overview: a planning status banner, why, what it does, planned `run-sandbox` usage, the build-arg table (the customize-toolchain skill requires it in the README), requirements, contributing and the license.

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
