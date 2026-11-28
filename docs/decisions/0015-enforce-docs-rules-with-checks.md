# 0015. Enforce the docs rules with a check script and Claude Code hooks

- **Date:** 2026-11-27
- **Area:** docs
- **Deciders:** Repository owner
- **Supersedes:** none

## Context

The docs rules ([0013](0013-agents-md-source-of-truth.md)) depended on agents following instructions. Two gaps meant future sessions could let docs drift:

- Claude Code loads `CLAUDE.md`, and may not load `AGENTS.md` on its own. A new session might never see the rules.
- The update-docs skill only loads when an agent judges it relevant. Nothing caught a doc edit made without it.

## Decision

- `CLAUDE.md` contains only imports of `AGENTS.md` and `docs/progress.md`. Rules never go in `CLAUDE.md`.
- `scripts/check-docs.sh` checks:
  - the 500-line limit;
  - stale terms, listed in `scripts/docs-stale-terms.txt`;
  - every doc registered in `AGENTS.md`;
  - relative links;
  - decision record naming, numbering, index and status history;
  - append-only records (through git, once the repository has commits);
  - `docs/progress.md` updated after other docs.
- `.claude/settings.json` runs the script through `scripts/hooks/docs-hook.sh`:
  - after every `.md` edit (`PostToolUse`), without the progress check;
  - before the agent finishes (`Stop`), with all checks.
  
  A failure is sent back to the agent to fix. The Stop hook never blocks twice in a row, so an agent can't get stuck.
- `.gitattributes` forces LF line endings, so the scripts keep working on Windows checkouts.

## Consequences

- Drift is caught mechanically in Claude Code sessions, not only by following instructions.
- Other agents, and humans, have to run `scripts/check-docs.sh` themselves. It can run as a pre-commit hook or in CI once the repository is under git.
- The script can't judge meaning. Contradictions that don't involve a listed stale term still need the skill's manual checklist.
- Agents must add old names to `scripts/docs-stale-terms.txt` when they rename or remove something.

## Alternatives considered

- **Instructions only.** Rejected: that was the gap.
- **A prompt or agent hook that reviews docs with a model.** Rejected for now: slower and costlier on every edit, and not deterministic. Could be added later for meaning-level checks.
- **markdownlint in the script.** Left out: it needs Node.js, which the planning repository doesn't otherwise need. The editor extension covers it for now.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-11-27: Accepted
