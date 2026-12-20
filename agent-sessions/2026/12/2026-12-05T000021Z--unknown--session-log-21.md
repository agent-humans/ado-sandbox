---
branch: aka5h2017/audit-agent-text-structure
worktree: unknown
base: unknown
head: unknown
agent: unknown
machine: unknown
status: merged
decisions: []
session: session-log-21
---

## Goal

Migrated from `docs/session-log.md` (decision 0033), entry 21 of 29:

### 2026-12-05: Session 6 (rules as code: decision 0036)

## Done

- Worktree branch `aka5h2017/audit-agent-text-structure`, rebased by hand onto local `main` (e58af62) at the owner's request; the first version was built on `origin/main`.
- Test first: `tests/check-conventions-test.bats` (red, then `scripts/check-conventions.sh`), `tests/bash-hook-test.bats` (red, then `.claude/hooks/bash-hook.sh`), `tests/ci-test.bats` (red, then `.github/workflows/checks.yml`), new guards tests, and a check-docs test that decision-record links are history. Suite 189/189 on macOS.
- **Shell writes:** `cp` to restore my own new files from the first version, a `sed -i` renumbering 0031 to 0036 in them, and `chmod +x` / `git update-index --chmod=+x` for the shell scripts (Edit can't set modes).
- Eval: the pilot (18 runs on the old base, before the owner's hold arrived) is saved under `eval/agent-text/results/pilot/` and excluded from the decision. Task P was obsolete on `main`, so the pre-registration was amended in its own commit (task R, the pre-commit hook) before the rebased runs started. **Shell writes:** generated `conditions/B/AGENTS.md` with `awk`, small Python rewrites of the eval harness, copies of result data into `results/`, and `biome format --write` on that data.
- **Hooks off for this session only, at the owner's request** ("disable hook for just this audit"): `.claude/settings.local.json` (git-ignored) sets `disableAllHooks`. The committed hooks and the eval runs' hooks are unchanged. I run every checker by hand before each commit, and delete the file at the end of the audit.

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
