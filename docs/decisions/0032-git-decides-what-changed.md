# 0032. Git decides which files changed for the progress check

- **Date:** 2026-11-28
- **Area:** dev-experience
- **Deciders:** Repository owner
- **Supersedes:** none (refines the "any change counts" rule of [0023](0023-guard-enforcement-and-prove-red.md))

## Context

[0023](0023-guard-enforcement-and-prove-red.md) requires `docs/progress.md` to be updated after any change in the repository. `scripts/check-docs.sh` checked this by comparing modification times: any file newer than progress.md counted as changed. In a fresh git worktree on macOS, that failed a session that changed nothing:

- **Checkout order.** Git writes `docs/` before `scripts/`, so on a file system with sub-second times every script is newer than progress.md, though none of them changed.
- **The worktree's `.git` file.** In a git worktree, `.git` is a pointer file, not a folder. The check only skipped `./.git/*`, so the pointer file, written last, counted as a change.

A timestamp says when a file was written, not whether it changed. Commits had the opposite gap: once a change was committed, nothing tied it to a progress update except the timestamp.

## Decision

In a git repository, `scripts/check-docs.sh` uses git to decide which files changed:

- **Uncommitted changes** (staged, unstaged or deleted) and **untracked files that git doesn't ignore** count as changed. Each one fails the check unless progress.md is changed in the working tree too, and is no older than the file.
- **Committed changes** are the files changed between the last commit that touched progress.md and `HEAD`. They fail the check unless progress.md is being updated in the working tree.
- **Exempt:** `docs/progress.md`, `.git` (file or folder), `vendor/`, `*.local.*` files, and the append-only `docs/session-log.md` and `docs/failures.md`. Files git ignores are not changes.

Outside a git repository, the check keeps comparing modification times, and also skips a `.git` file.

## Consequences

- A fresh clone or worktree passes until something actually changes.
- Touching progress.md without changing it no longer counts as an update. Tests that stood in for a handoff with `touch` now append text, through `update_progress` in `tests/helpers/docs.bash`.
- Committing a change without updating progress.md now fails the check, even after the commit. Before, it only failed while the timestamps happened to show it.
- Files git ignores, such as a future `node_modules/`, no longer need their own exemption.
- The check now depends on `git`, which the repository already needs for the append-only check ([0023](0023-guard-enforcement-and-prove-red.md)).

## Alternatives considered

- **Skip `.git` and ignore files with the same time as progress.md.** Rejected: it fixes the reported case, but sub-second checkout order still breaks it, and committed changes stay unchecked.
- **Only look at uncommitted changes.** Rejected: a session could commit and skip the handoff, which is weaker than 0023.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-11-28: Accepted
- 2026-11-28: Superseded by [0033](0033-one-file-per-session-no-shared-files.md)
