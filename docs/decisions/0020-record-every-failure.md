# 0020. Record every failure in an append-only `docs/failures.md`

- **Date:** 2026-11-27
- **Area:** dev-experience
- **Deciders:** Repository owner
- **Supersedes:** none

## Context

Agents work on ci-sandbox across many sessions, and each new session starts without memory of what went wrong before. The same mistakes then come back: a fragile `sed` edit, a Windows path issue, a checker that locks out its own repair, a hook blocking a write. `docs/progress.md` keeps the overall state, but it's rewritten to stay current, and it doesn't record individual failures.

## Decision

- Every failure is appended to **`docs/failures.md`** as one recorder line: `- <UTC time> · <tool or source> · <command, file or subject> · <error>`.
- The file is **append-only**. Lines are never edited or deleted. When a failure teaches something, an agent appends an indented `- Lesson:` line under it.
- `scripts/hooks/failure-hook.sh` writes the lines, through Claude Code hooks in `.claude/settings.json`:
  - **PostToolUseFailure**: any failed tool call, such as a failing command, test run or edit.
  - **StopFailure**: a turn that ends on an error.
  - **Blocks by our own hooks**: `tests-hook.sh` and `docs-hook.sh` record a line whenever they block a write or the end of a turn.
  - **SessionStart**: prints the latest 15 entries into the new session's context.
- The recorder keeps each entry to one line, cuts long commands and errors short, and redacts common secret patterns (`Authorization:` headers, `token=`, `password=` and similar). It never fails, so a broken recorder can't get in the way of the work.
- `scripts/check-docs.sh` treats `docs/failures.md` as history, like decision records. A new entry never trips the stale-term check or the "progress.md is older" check.
- The recorder was built test-first (`tests/failure-hook-test.sh`), and is listed in `tests/artifact-paths.txt`.

## Consequences

- New sessions start with the recent failures in view. Repeated failures become visible, and can be promoted to known issues in `docs/progress.md`.
- **The log is noisy.** Every failed command is recorded, including expected ones such as a `grep` that finds nothing, and the red runs of test-first. Lesson lines and progress.md give the signal; the log is the raw record.
- The file grows without limit. Rotating or archiving it is a later decision.
- Redaction is best-effort. Secrets must still never be put in commands.
- Only Claude Code sessions record automatically. Other agents and humans append lines by hand, or call `failure-hook.sh note <source> <message>`.

## Alternatives considered

- **Record failures in `docs/progress.md`.** Rejected: progress.md is rewritten to stay current, and failures would crowd out the handoff.
- **Record only test failures.** Rejected: the repository owner wanted every failure, and many lessons so far came from non-test failures (edits, shell quoting, hooks).
- **Import the whole log into `CLAUDE.md`.** Rejected: it would grow without limit. The SessionStart hook shows only the recent entries.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-11-27: Accepted
- 2026-11-27: Superseded by [0021](0021-failures-are-implementation-failures.md)
