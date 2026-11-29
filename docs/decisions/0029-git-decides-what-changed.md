# 0029. Git decides which files changed since the last progress update

- **Date:** 2026-11-28
- **Area:** docs
- **Deciders:** Repository owner
- **Supersedes:** none (refines how [0023](0023-guard-enforcement-and-prove-red.md)'s "any change counts" rule is checked)

## Context

Decision [0023](0023-guard-enforcement-and-prove-red.md) requires `docs/progress.md` to be newer than every changed file. `scripts/check-docs.sh` checked this by comparing the modification time of every file in the tree with progress.md. Timestamps don't say what changed:

- A fresh clone, checkout or worktree writes the files in path order, so files after `docs/` (`scripts/`, `tests/`) come out newer than progress.md. The Stop hook then blocked a session in a new worktree that had changed nothing.
- In a worktree, `.git` is a file, not a folder, so the `.git/` exemption missed it.
- Git-ignored files, such as the `node_modules/` that decision [0025](0025-install-bats-with-pnpm.md) brings, would count as changes.

## Decision

In a git repository with at least one commit, a file counts as changed only if git says so: it differs from `HEAD` (staged or not), or it is untracked and not ignored. Each changed file must still be no newer than progress.md. The exemptions from 0023 stay: `.git`, `vendor/`, `*.local.*`, `docs/session-log.md` and `docs/failures.md`.

Without git, or before the first commit, every file in the tree is a candidate, as before, and a `.git` file is exempt like the `.git/` folder.

## Consequences

- A fresh clone, checkout or worktree passes the check, and ignored files never trip it.
- Files committed during a session no longer count once committed, so a session that commits its work without updating progress.md passes. The rule to commit only once all checks pass (`AGENTS.md`) covers this, because the Stop hook runs before the commit.
- A deleted file isn't detected. That was already true with timestamps.
- When the repository root isn't the git top level (for example, a copy inside another repository), the check falls back to scanning every file.

## Alternatives considered

- **Only exempt the `.git` file.** Rejected: it fixes the worktree symptom, but not checkouts or ignored files.
- **Also check the commits ahead of the upstream branch (`@{u}..HEAD`).** Rejected for now: a branch without an upstream would need another fallback, and committing only after the checks pass already covers it.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-11-28: Accepted
