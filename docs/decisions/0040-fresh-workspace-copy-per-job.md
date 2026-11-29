# 0040. Give each job a fresh copy of the workspace; only artifacts come back

- **Date:** 2026-11-28
- **Area:** sandbox
- **Deciders:** Repository owner
- **Supersedes:** none

## Context

With a fresh container per job ([0038](0038-fresh-container-per-job.md)), each job needs a workspace at `/__w/1/s`. Sharing one read-write host mount is simple, but lets one job's files reach later jobs and changes the user's checkout. On hosted agents each job checks out the repository fresh. Something also has to come back to the host, or the user can't see what a run produced.

## Decision

- **The host workspace is mounted read-only** into each job's container, at a staging path. Before the first step, the container copies it into `/__w/1/s`, owned by `vsts`. Steps change only that copy. `checkout: self` uses it; `checkout: none` leaves `/__w/1/s` empty.
- **The workspace copy is discarded** when the job's container is removed. A run never changes the host workspace.
- **Each job's `/__w/1/a`** (`BUILD_ARTIFACTSTAGINGDIRECTORY`) is a host folder for that job inside a per-run results folder, so artifacts survive the run. The results folder's default location is still open.
- **Jobs share nothing except output variables.** `publish:` and `download:` stay rejected ([0012](0012-bash-only-steps.md)), so artifacts don't pass between jobs.

## Consequences

- Closer to hosted agents, and the user's checkout is safe from steps that delete or rewrite files.
- A pipeline whose later job reads files an earlier job wrote to the workspace fails locally. In ADO it would fail too, unless it used artifacts, which are tasks.
- Copying the workspace costs time for large repositories. `.git` is copied too, because pipelines often use it.
- Users who want to inspect generated files write them to `/__w/1/a`.

## Alternatives considered

- **A shared read-write host mount.** Simple, but jobs see each other's files and the run changes the checkout.
- **Copy back the last job's workspace,** or **keep every job's workspace copy.** More to inspect, but either the checkout changes or disk use grows. The owner chose artifacts only.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-11-28: Accepted
