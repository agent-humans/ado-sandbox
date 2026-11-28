# 0001. Record architecture decisions

- **Date:** 2026-11-27
- **Area:** docs
- **Deciders:** Repository owner
- **Supersedes:** none

## Context

Decisions about ci-sandbox are being made quickly during planning, and they are currently spread across `AGENTS.md`, `docs/architecture.md` and chat history. Later contributors, human or AI, need to know what was decided, why, and what was rejected, without re-arguing settled questions.

## Decision

Keep decision records in `docs/decisions/`, one Markdown file per decision, numbered in order. Records are **append-only**: once a record is added, its existing text is never edited. Status changes are appended to its status history, and a changed decision gets a new record that supersedes the old one. The rules are in [README.md](README.md).

## Consequences

- There is a permanent, reviewable history of why ci-sandbox is the way it is.
- Changing a decision costs one new short file, which keeps changes deliberate.
- `docs/architecture.md` summarizes decisions and links to their records, instead of being the only place they live.

## Alternatives considered

- **Only the key decisions table in `docs/architecture.md`.** Rejected: it gets edited in place, so the history and reasoning of changed decisions are lost.
- **Git history only.** Rejected: hard to find, and it doesn't capture the alternatives considered.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-11-27: Accepted
- 2026-11-28: Superseded by [0026](0026-proposed-drafts-accepted-append-only.md) (Proposed records are drafts; decided records are append-only)
