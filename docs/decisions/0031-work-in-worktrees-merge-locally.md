# 0031. Work in worktrees; merge locally when the checks pass

- **Date:** 2026-11-28
- **Area:** dev-experience
- **Deciders:** Repository owner
- **Supersedes:** none

## Context

Agents committed straight onto `main` in the main checkout, because `AGENTS.md` said only "commit at the end of a change". Several agents work on the repository at once, some in Orca worktrees, so changes made on `main` mix unfinished work into the shared branch. The repository owner wants all work done in worktrees, and allowed merging into local `main` without review once the tests pass.

## Decision

- **Every change is made in its own git worktree, on its own branch**, created before the first edit: `orca worktree create --name <task> --branch <task>` when Orca is available, otherwise `git worktree add`. Nothing is edited or committed on `main` in the main checkout.
- **Commit in the worktree** once all checks pass, as before.
- **Merge into local `main`** (`git merge` from the main checkout) when the verify-change checks pass in the worktree. A check that can't run counts as not passed: say so, and merge only with the owner's OK.
- **After merging, run the checks on `main` again.** A problem found there is fixed in a worktree, not on `main`.
- **Pushing still needs the owner's request.**

## Consequences

- `main` only receives verified, finished changes, and parallel agents don't step on each other.
- Claude Code's hooks run against the project folder where the session started. A session started in the main checkout doesn't check edits in another worktree, so run `scripts/check-docs.sh`, `scripts/check-tests.sh --all`, `scripts/check-guards.sh`, `scripts/check-lint.sh` and `tests/run-all.sh` in the worktree yourself, or start the session in the worktree.
- Each worktree needs its own `pnpm install --frozen-lockfile`, because `node_modules/` isn't shared.
- Branches based on unmerged branches (stacked work) have to be merged in order.

## Alternatives considered

- **Commit on `main` directly (the old practice).** Rejected by the repository owner.
- **Pull requests on GitHub for every change.** Rejected: the owner allowed local merges once the tests pass.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-11-28: Accepted
