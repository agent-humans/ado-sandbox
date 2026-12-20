---
branch: unknown
worktree: unknown
base: unknown
head: unknown
agent: unknown
machine: unknown
status: merged
decisions: []
session: session-log-16
---

## Goal

Migrated from `docs/session-log.md` (decision 0033), entry 16 of 29:

### 2026-11-28: Session 6 (progress check uses git)

## Done

- Ran in parallel with sessions 4 and 5, on the same macOS machine, in another git worktree (branch `pilotfish`, later renamed `list-vendor-folder-contents`).
- A read-only question ("what is in vendor/?") was blocked by the Stop hook: check-docs said progress.md was older than `.git` and every script, though nothing had changed. Two causes: checkout writes `docs/` before `scripts/`, and APFS keeps sub-second times; and a worktree's `.git` is a pointer file that `-not -path './.git/*'` didn't skip (session 4's known issue 9).
- The owner asked for the fix. Decision **0032** (Accepted) refines 0023: in a git repository, git decides what changed. That means uncommitted and untracked files that git doesn't ignore, and files committed since progress.md's last commit. The commit part is my addition, so that committing doesn't get past the check, which would be weaker than 0023. Outside git, modification times still decide, and `.git` is skipped.
- Test-first: 10 new cases in `check-docs-test.bats` (fresh checkout, worktree `.git`, uncommitted, untracked, ignored, committed with and without progress). Red: 4 of 34, for the expected reasons. Green after the `check-docs.sh` change, except 3 older decision-record tests that stood in for a handoff with `touch progress.md`. Under 0032, touching without changing doesn't count. Their assertions are unchanged; their setup now calls a new `update_progress` helper in `tests/helpers/docs.bash`. Suite 120/120 before the merge. `check-red.sh tests/check-docs-test.bats`: red OK.
- Ran the suite in a scratch copy with the vendored bats made executable (known issue 9), plus, before the merge, test-only shims for GNU `touch -d` and `sed -i`. Nothing in the repository changed for this. shellcheck isn't installed, so the scripts are still unlinted.
- Docs: `AGENTS.md` (the session finish line), the update-docs skill, the decisions index, the architecture decision table, progress.md.
- The owner asked to push, but this machine has no GitHub sign-in, so the owner chose to merge into `main` locally instead.
- **Merging into `main`:** `main` moved twice while this branch was open: session 4's handoff, then session 5's `biome-lint` and `worktree-workflow`, which took decision numbers 0029–0031. So my record was renumbered from 0029 to 0032 in a commit of its own, before the merge. The append-only check flagged that rename, because the record was committed as Accepted on this branch. It never reached `main`, and only its number changed, not the decision. The merge kept `main`'s `node_modules/` exemption (now in both the git and non-git paths), its `sed_inplace` and `touch -t` test helpers, and its handoff. My new tests moved from `touch -d` to `touch -t` to match. Session 4's known issue 9 and its next step were dropped as fixed. The awaiting-owner item about merging `biome-lint` and `worktree-workflow` now says they're already in `main`.
- **Shell writes:** `git mv` for the renumbering, and `git merge`, which wrote the conflict markers I then resolved with Edit.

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
