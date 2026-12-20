---
branch: unknown
worktree: barracuda
base: unknown
head: unknown
agent: unknown
machine: macOS
status: merged
decisions: []
session: session-log-22
---

## Goal

Migrated from `docs/session-log.md` (decision 0033), entry 22 of 29:

### 2026-12-12: Land PR #2 (rules as code; eval stopped) (macOS, worktree `barracuda`)

## Done

- **Task:** the owner asked for all pending work to be merged. The owner **stopped the agent-text eval**: no more replicate or judge runs. The results of the finished runs were lost (they lived only in a temporary folder), so no prune decision comes from the eval and nothing was deleted on its strength.
- Deleted `.claude/settings.local.json` (git-ignored; hooks off for the audit only), as the previous entry promised.
- **Rebase** of the branch's 7 commits from e58af62 onto `origin/main` (4d75ef9). Conflicts only in `docs/progress.md` (took the branch's line, then rewrote the file) and `docs/session-log.md` (kept both sides: PR #1's entries, then this branch's).
- Added `eval/agent-text/README.md` (stopped by the owner, results lost, rerun after build wave 2 with real build tasks) and a dated addendum to decision 0036 saying the same. progress.md: next step 5 is the rerun; known issue 1 now names CI.
- **CI bug, first CI run:** check-docs failed in CI because the workflow unpacked ShellCheck inside the checkout, so `shellcheck-v0.11.0/` showed up as changed files newer than progress.md. Test first: a new `tests/ci-test.bats` case (red: no `-C "$RUNNER_TEMP"`), then the workflow unpacks into `$RUNNER_TEMP`. My first version of the test grepped for a string the fix removes; corrected (a test fault, not an implementation attempt).
- **Checks:** `tests/run-all.sh` 190/190; `check-red.sh --all` all 14 files red; check-docs, `check-tests.sh --all`, check-guards, check-lint, check-shell (35 files) and check-conventions pass.
- **Shell writes:** conflict resolution during the rebase (`git checkout --theirs` for progress.md, and a small Python script that kept both sides of the session-log conflict), because the Edit tool can't resolve a rebase step in place.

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
