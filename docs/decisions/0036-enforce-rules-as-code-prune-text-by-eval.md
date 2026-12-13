# 0036. Enforce rules as code, and keep agent-facing text only when an eval shows it helps

- **Date:** 2026-12-05
- **Area:** docs
- **Deciders:** Repository owner (requested in the agent-text audit task)
- **Supersedes:** none

## Context

By 2026-12-05 the repository had about 100 KB of always-on or binding agent-facing text (`AGENTS.md`, `CLAUDE.md`, `docs/progress.md`, four skills, `docs/architecture.md`, `docs/network.md`, `docs/layout.md`, the rules in `docs/decisions/README.md`) and no sandbox code. Much of it restated what the checkers already enforce, or stated rules a machine could check. The owner asked for every claim to be sorted into: restates code (delete), mechanically enforceable (turn into a check, then delete), or judgment (keep only if concise), and for the remaining text to earn its place in a blinded ablation eval.

## Decision

1. **A rule a machine can check is a check, not prose.** New checks:
   - `scripts/check-conventions.sh` (Stop hook and CI): shell shebang and `set -euo pipefail` (or a stated `no-errexit` reason), executable shell scripts, `.gitattributes` LF rules, `CLAUDE.md` imports only, Python standard library plus `yaml`, no Python test frameworks, pinned and matching `ubuntu:YY.MM` bases, `compose.yaml` name, workspace mount and no privilege, capabilities, host network or Docker socket, no installs in the sandbox's own code, no secrets, skill frontmatter, and `# Requirement:`/`# Covers:` lines in every test. ShellCheck stays in `scripts/check-shell.sh` (0035).
   - `.claude/hooks/bash-hook.sh` (PreToolUse on Bash): blocks piped test runs and in-place shell edits (`sed -i`, `perl -i`).
   - `.github/workflows/checks.yml`: CI runs the suite and every checker, including `check-lint.sh`, `check-shell.sh` and `check-red.sh --all`, on each push and pull request, so agents other than Claude Code are covered (known issue 1).
   - `scripts/check-docs.sh`: links in numbered decision records are history and are no longer checked, as stale terms aren't, so removing a doc never forces an edit to an append-only record.
   - `scripts/check-guards.sh` requires all of the above.
2. **Remaining text is kept only by measurement.** The prune rule, rubric and tasks are pre-registered in `eval/agent-text/preregistration.md` before any run. The eval compares the full text (A), domain-only text (B) and minimal root instructions (C). The larger text set is dropped unless its median score beats the smaller one by at least 2 points out of 10. The result is recorded in `eval/agent-text/scorecard.md` and acted on in the same change.
3. Decision records, `docs/session-log.md` and `docs/failures.md` are history. They are not pruned (0026), and they are the same in every eval condition.

## Consequences

- Rules can't drift from what is enforced, and other agents get them through CI rather than by reading.
- Scripts that may not stop on errors carry a one-line reason, checked by the conventions check.
- The eval is small (3 runs per condition per task), so its result is evidence, not proof. Its threats to validity are written down in the scorecard.

## Alternatives considered

- **Keep the prose and add checks beside it.** Rejected: duplicated rules drift, and the text costs context on every task.
- **Delete text by judgment alone.** Rejected by the owner: the remaining text has to be shown to help.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-12-05: Accepted

## Addendum 2026-12-12

The owner stopped the eval before it finished, and the results of the runs that had finished were lost (they lived only in a temporary folder). There is no `scorecard.md`, and no text was pruned on the strength of the eval. The eval is to be rerun after build wave 2, with real build tasks; see `eval/agent-text/README.md`. This addendum changes nothing in the decision above.
