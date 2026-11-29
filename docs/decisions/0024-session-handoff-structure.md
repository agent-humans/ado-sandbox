# 0024. Keep the session handoff short, explicit and current

- **Date:** 2026-11-27
- **Area:** docs
- **Deciders:** Repository owner
- **Supersedes:** none

## Context

New sessions load `AGENTS.md` and `docs/progress.md` through `CLAUDE.md`. A review found four ways this handoff would degrade:

- **Startup context grows.** The session log inside progress.md was already 85 of its 144 lines, and every session adds to it.
- **Questions waiting on the owner aren't tracked.** Open questions, Proposed decisions and pending offers aren't marked as the owner's to answer, so a session might settle them itself or build on them.
- **The environment is rediscovered.** Docker, shellcheck, bats and Git Bash quirks are found again each session.
- **The owner's preferences live only in chat.** Planning days, asking before downloads, and recording decisions aren't written anywhere.

## Decision

- **The session log moves to `docs/session-log.md`.** It's append-only, one entry per session at the bottom, and it is **not** loaded at session start.
- **`docs/progress.md` describes only the present**, in these sections:
  - Current state;
  - Environment;
  - Awaiting the repository owner;
  - Known issues;
  - Next steps.

  It's rewritten to stay true and kept short.
- **"Awaiting the repository owner"** lists everything that needs the owner: open questions that block work, Proposed decisions, and offers waiting for an answer. `AGENTS.md` forbids resolving these without the owner, and forbids building on a Proposed decision without saying so.
- **`scripts/doctor.sh`** reports which tools are available (`--markdown` produces a table for progress.md's Environment section). It's built test-first and covered by `tests/doctor-test.bats`.
- **`AGENTS.md` gets a "Working with the repository owner" section** with their standing preferences. It also gets a rule to change repository files with the Edit and Write tools, not shell commands, so the hooks see the change. A shell write is allowed only as an explained repair, recorded in the session log.

## Consequences

- Startup context stays roughly constant: the history grows in a file nobody loads by default.
- Decisions that belong to the owner are visible in the first file a session reads.
- Agents other than Claude Code read the same files, so they get the same handoff.
- The session log must still be appended at the end of every session. The docs Stop hook requires progress.md to be current, not the log itself.

## Alternatives considered

- **Keep the log in progress.md and only import its top part.** Rejected: Claude Code imports whole files.
- **Claude memory for the owner's preferences.** Rejected as the only place: other agents don't see it, and the repository should carry its own working rules.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-11-27: Accepted
- 2026-11-28: Superseded by [0033](0033-one-file-per-session-no-shared-files.md)
