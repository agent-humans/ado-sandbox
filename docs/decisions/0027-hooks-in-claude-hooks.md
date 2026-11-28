# 0027. Keep the Claude Code hook scripts in `.claude/hooks/`

- **Date:** 2026-11-28
- **Area:** dev-experience
- **Deciders:** Repository owner
- **Supersedes:** none

## Context

The hook scripts (`docs-hook.sh`, `tests-hook.sh`, `failure-hook.sh` and `context-hook.sh`) lived in `scripts/hooks/`, beside the checkers they call. Decisions [0015](0015-enforce-docs-rules-with-checks.md), [0017](0017-enforce-test-presence-with-hooks.md), [0021](0021-failures-are-implementation-failures.md) and [0022](0022-report-context-window-at-stop.md) name that path. Each script reads Claude Code's hook JSON, so they are Claude Code glue. The repository owner wants them in `.claude/hooks/`, the usual place, next to `.claude/settings.json` and the skills.

## Decision

- The hook scripts live in **`.claude/hooks/`**. `.claude/settings.json` runs them from there through `$CLAUDE_PROJECT_DIR`.
- The checkers stay in `scripts/`: `check-docs.sh`, `check-tests.sh`, `check-guards.sh`, `check-red.sh` and `doctor.sh`. Any agent or human can run them, and the hooks call them.
- **`.claude/hooks/*` is an artifact pattern** in `tests/artifact-paths.txt`, and `scripts/check-guards.sh` requires both the pattern and the four scripts. Every hook script needs a covering test, as before.
- Recording a failure by hand becomes `bash .claude/hooks/failure-hook.sh note ...`.
- This changes only the path in the earlier records. What they decided stays. Those records are append-only and keep the old path, and `scripts/docs-stale-terms.txt` stops it coming back into current docs.

## Consequences

- Claude Code configuration and the scripts it runs sit together under `.claude/`.
- Agents other than Claude Code run the checkers in `scripts/` and never need the hooks, except for `failure-hook.sh note`, which now lives under `.claude/`.
- Old decision records and the session log still say `scripts/hooks/`, which is correct as history.

## Alternatives considered

- **Keep `scripts/hooks/`.** The scripts stay beside the checkers, and `scripts/*` already covers them. The repository owner chose the `.claude/` convention.
- **Move the checkers into `.claude/` too.** Rejected: they are agent-neutral, and AGENTS.md tells other agents to run them.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-11-28: Accepted
