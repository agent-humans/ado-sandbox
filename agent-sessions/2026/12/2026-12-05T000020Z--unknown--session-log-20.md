---
branch: unknown
worktree: reconcile-main
base: unknown
head: unknown
agent: unknown
machine: macOS
status: merged
decisions: []
session: session-log-20
---

## Goal

Migrated from `docs/session-log.md` (decision 0033), entry 20 of 29:

### 2026-12-05: Merge `origin/main` (PR #1) into `main`, then push (macOS, worktree `reconcile-main`)

## Done

- **Task:** local `main` (e58af62) was 13 commits ahead of `origin/main` and 4 behind. PR #1 (merge 1de418a) had done the same work as local `main` in parallel. Merged with `git merge --no-ff origin/main`; no rebase, so e58af62 stays an ancestor for PR branches #2 and #3. The owner approved the push.
- **Not reused:** the first commit of `planning-decisions` (cb56773) is the same merge, but it kept PR #1's decisions as new records 0036 and 0037. Open PRs #2 and #3 each add a 0036, so the coordinator chose to leave those records out instead.
- **Dropped from the tree** (still in history at 1de418a): `origin/main`'s decision 0029 (git decides what changed), replaced by local 0032; its decision 0030 (bats from GitHub tags through pnpm), replaced by local 0034; and `tests/deps-test.bats`, covered by local `tests/bats-deps-test.bats`.
- **Conflicts** (22 files: AGENTS.md, architecture, layout, progress, session log, decisions 0025 and README, the test-first skill, package.json, pnpm-lock.yaml, check-docs, check-guards, check-red, docs-stale-terms, doctor, run-all, common.bash, artifact-paths and four test files): all resolved to local `main`'s version, which already has the same change. `.gitignore` and `tests/check-red-test.bats` auto-merged with duplicates (a second `node_modules/` line; a second "bats can't start" test), so they were reset to local `main` too.
- **Came in from PR #1:** the `*.bats` → `shellscript` association in `.vscode/settings.json`, its three `failures.md` entries with their `Lesson:` lines, and its session-log entry (above), with a note that its 0029 and 0030 are `origin/main`'s numbers.
- **Checks:** `pnpm install --frozen-lockfile` up to date; `tests/run-all.sh` 160/160; `check-red.sh --all` all 11 files red; check-docs, `check-tests.sh --all`, check-guards, check-lint and check-shell (25 files, ShellCheck 0.11.0) pass.
- **Shell writes:** conflict resolution with `git checkout <commit> -- <paths>` and `git rm`, because the Edit tool can't choose a side of a merge for 22 files. The docs edits used Edit.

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
