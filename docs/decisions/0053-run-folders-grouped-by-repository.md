# 0053. Group run folders by the pipeline's repository

- **Date:** 2026-11-28
- **Area:** dev-experience
- **Deciders:** Repository owner
- **Supersedes:** [0051](0051-numbered-run-folders-in-checkout.md)

## Context

[0051](0051-numbered-run-folders-in-checkout.md) kept each run's results in `runs/<n>/` in the ci-sandbox checkout, in one number sequence for every pipeline. When ci-sandbox runs pipelines from several repositories, their runs mix in one list. The owner wants runs under a folder named after the repository the pipeline comes from, or a name the user gives.

## Decision

- Each run's results live in **`runs/<repo>/<n>/`** in the ci-sandbox checkout. `runs/` is git-ignored, as before.
- **`<repo>`** is the name given with `run-sandbox --repo <name>`. Without it, `<repo>` is the name of the git repository holding the workspace (the name of its top-level folder), or the workspace folder's own name when it isn't in a git repository.
- The name is made safe for a folder: lowercase, with any character other than letters, digits, `.`, `_` and `-` replaced by `-`. A name that is empty, `.` or `..` is refused.
- **`<n>`** counts per repository: a repository's runs are numbered 1, 2, 3 and so on, independently of other repositories. A new run takes that repository's highest number plus one, created atomically, retrying with the next number if it exists.
- Unchanged from 0051: one subfolder per job, named after its stage and job, mounted at that job's `/__w/1/a`; nothing is deleted automatically; the runner prints the run's folder at the start and in the summary.

## Consequences

- Each repository's runs are listed together, and their numbers read as that repository's run history.
- Two different repositories with the same folder name share a `<repo>` folder unless the user gives `--repo`.
- Run numbers and Compose project numbers ([0052](0052-own-compose-project-per-concurrent-run.md)) are separate sequences.

## Alternatives considered

- **One sequence for all runs** ([0051](0051-numbered-run-folders-in-checkout.md)). Simpler, but mixes repositories.
- **The name from the pipeline YAML** (for example its `name:`). Fully built YAML often has no useful name, and it says nothing about which repository it came from.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-11-28: Accepted
