# 0028. AGENTS.md is a short index under 100 lines; detail lives in linked docs and skills

- **Date:** 2026-11-28
- **Area:** docs
- **Deciders:** Repository owner
- **Supersedes:** [0013](0013-agents-md-source-of-truth.md)

## Context

[0013](0013-agents-md-source-of-truth.md) capped `AGENTS.md` at 500 lines and kept layout, conventions, verification, the pipeline feature list and the toolchain rules in it. By 2026-11-28 it was 349 lines. Every agent loads the whole file on every task, which costs context and buries the rules that matter most. The repository owner wants it under 100 lines without losing any information, with detail moved into skills (preferred) or `docs/`.

## Decision

- **`AGENTS.md` is the entry point and source of truth, capped at 100 lines.** `scripts/check-docs.sh` enforces this. It holds:
  - the purpose;
  - an index of every doc and every skill, each with when to read it;
  - the session rules and working with the repository owner;
  - the hard requirements and "things not to do", **in full**;
  - the conventions;
  - one-line summaries, with links, for everything else.
- **Detail lives in the docs and skills that `AGENTS.md` links, and it is binding.** If one of them disagrees with `AGENTS.md`, `AGENTS.md` wins and the other is corrected. Every docs update still starts at `AGENTS.md` (its summary line or its link) and flows down, as the [update-docs skill](../../.claude/skills/update-docs/SKILL.md) describes.
- **Where the moved content lives:**

  | Content | Home |
  | --- | --- |
  | Network allowlist design, file format, rules, blocked-host report | `docs/network.md` |
  | Expected repository layout | `docs/layout.md` |
  | Pipeline support (runner rules) | `docs/architecture.md` §4.3 |
  | Test-first details, bats conventions, coverage enforcement, failure recording | `.claude/skills/test-first/SKILL.md` |
  | Docs process, decision-record rules, `check-docs.sh` checks, hooks and guards, the line limit | `.claude/skills/update-docs/SKILL.md` |
  | Toolchain customization and runtime installs with sudo | `.claude/skills/customize-toolchain/SKILL.md` |
  | Verifying changes (definition of done) | `.claude/skills/verify-change/SKILL.md` |

- **Every skill is linked from `AGENTS.md`.** `check-docs.sh` checks this, so agents other than Claude Code find the rules too. Skills are plain Markdown that any agent can read.

## Consequences

- `AGENTS.md` costs far less context, and the rules that always apply stay in view.
- Agents have to follow links for detail. The index says which skill to read before which kind of work.
- Rules now live in several binding files, so keeping them consistent depends on the update-docs flow and on `check-docs.sh`.

## Alternatives considered

- **Keep the 500-line cap (0013).** Rejected by the repository owner as too bloated.
- **Move detail only to `docs/`.** Rejected: the owner prefers skills for procedures, because they load when the work starts.
- **Squeeze lines together to fit.** Rejected: that hides rules instead of moving them.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-11-28: Accepted
