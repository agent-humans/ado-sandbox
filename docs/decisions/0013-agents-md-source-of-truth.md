# 0013. AGENTS.md is the source of truth, capped at 500 lines

- **Date:** 2026-11-27
- **Area:** docs
- **Deciders:** Repository owner
- **Supersedes:** none

## Context

Agents load `AGENTS.md` on every task, and docs drift apart when they are updated independently.

## Decision

`AGENTS.md` is the source of truth. Every docs update starts there and then flows down through `docs/`, following the [update-docs skill](../../.claude/skills/update-docs/SKILL.md). `AGENTS.md` has a hard limit of 500 lines. Detail that would push it over moves to `docs/`, leaving a summary and a link.

## Consequences

- One place to check first, and a fixed order for updates.
- Long detail lives in `docs/`, so agents need to follow links for it.

## Alternatives considered

- **Independent docs.** Rejected: they drift.
- **No size limit.** Rejected: the file would grow until agents can't use it well.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-11-27: Accepted
- 2026-11-28: Superseded by [0028](0028-agents-md-index-under-100-lines.md) (cap lowered to 100 lines; detail moved to linked docs and skills)
