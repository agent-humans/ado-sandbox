# 0057. Bash steps in examples and fixtures call a script file; no inline bash

- **Date:** 2026-12-13
- **Area:** testing
- **Deciders:** Repository owner
- **Supersedes:** none

## Context

The example and fixture pipelines in `examples/` and `tests/fixtures/` are what ci-sandbox is tested against, and what users copy. Steps written inline hide their logic in YAML strings that ShellCheck, Biome and the shell conventions in `AGENTS.md` never see. In ADO, the file-based `Bash@3` task (`filePath:`) is a task, and every task is rejected ([0012](0012-bash-only-steps.md)), so a step that runs a script file has to be written as a one-line `bash:` or `script:` step. The owner set this rule while reviewing the build specs on 2026-12-13.

## Decision

1. **Every `bash:` and `script:` step body** in the example and fixture pipelines and step lists (YAML files under `examples/` and `tests/fixtures/`) is a single call to a script file that exists in the repository, for example `bash: ./examples/pipelines/scripts/azure-signin.sh`. The body is one line: the script's path, relative to the repository root (or after `$(Build.SourcesDirectory)/` or `$(System.DefaultWorkingDirectory)/`), optionally followed by arguments. No logic is inline: no second command, no `;`, `&&`, `||`, `|`, redirection, backquotes or `$(...)` command substitution. ADO macros such as `$(Configuration)` are allowed as arguments.
2. **The only exceptions** are fixtures that exist to test rejection or unexpanded input, such as `synthetic-task.full.yml` and `synthetic-unexpanded.full.yml`. Each says so with a `# conventions: inline-bash (<reason>)` line, as `# conventions: no-errexit (<reason>)` does for shell scripts.
3. **A check enforces it:** `scripts/check-conventions.sh`, which already runs as a Stop hook and in CI, fails any step that breaks the rule and names the file, the step and the reason. The fixtures spec builds the check.

The rule is about this repository's examples and fixtures. The runner still runs any `bash:` or `script:` body a user's pipeline holds.

## Consequences

- Every line of step logic in the examples is a shell script that ShellCheck and the shell conventions check.
- Fixtures that test step-body behavior (macro expansion, logging commands, exit codes) need a small script next to them, with its behavior in the script and its inputs in arguments or `env:`.
- `AGENTS.md` is at its 100-line limit, so the rule lives in this record and the check, not in a Conventions line.

## Alternatives considered

- **Allow inline bodies up to a few lines.** Not chosen by the owner: any inline logic escapes the shell checks.
- **Use `Bash@3` with `filePath:`.** Not possible: it is a task, and tasks are rejected ([0012](0012-bash-only-steps.md)).
- **Leave it to review.** Not chosen: rules that a machine can check are checked by code ([0036](0036-enforce-rules-as-code-prune-text-by-eval.md)).

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-12-13: Accepted
