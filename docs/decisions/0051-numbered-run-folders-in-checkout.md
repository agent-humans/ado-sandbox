# 0051. Keep each run's results in a numbered folder in the ci-sandbox checkout

- **Date:** 2026-11-28
- **Area:** dev-experience
- **Deciders:** Repository owner
- **Supersedes:** none

## Context

Each job's `/__w/1/a` comes back to the host, in a per-run results folder ([0040](0040-fresh-workspace-copy-per-job.md)). Its default location was an open question in `docs/architecture.md` §10: inside the user's workspace (but then a run writes into the checkout), the current directory, or the ci-sandbox checkout. How long old runs are kept was open too.

## Decision

- Results live in the **ci-sandbox checkout**, under `runs/`, beside `bin/run-pipeline.py`. `runs/` is git-ignored.
- **Each run gets a numbered folder:** `runs/1/`, `runs/2/`, and so on. A new run takes the highest existing number plus one, and creates its folder atomically, retrying with the next number if it already exists.
- **Each job has a subfolder** in its run's folder, named after its stage and job, which is mounted at the job's `/__w/1/a`.
- **Nothing is deleted automatically.** Old run folders stay until the user removes them.
- The runner prints the run's folder at the start and in the summary.

## Consequences

- The user's workspace is never written to, as [0040](0040-fresh-workspace-copy-per-job.md) requires.
- Run numbers are easy to type and sort. They are local to one checkout and say nothing about when the run happened.
- `runs/` grows without limit; users clean it themselves.
- Concurrent runs (still an open question) at least don't share a results folder.

## Alternatives considered

- **Inside the workspace.** The run would write into the user's checkout.
- **The current directory.** Results would scatter wherever `run-sandbox` was called from.
- **Timestamped folders, or keeping only the last N runs.** Not chosen by the owner.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-11-28: Accepted
- 2026-11-28: Superseded by [0053](0053-run-folders-grouped-by-repository.md) (run folders grouped by the pipeline's repository)
