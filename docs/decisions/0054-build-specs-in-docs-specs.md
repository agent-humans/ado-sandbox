# 0054. Plan the build as checked specs in docs/specs/

- **Date:** 2026-12-05
- **Area:** docs
- **Deciders:** Repository owner
- **Supersedes:** none

## Context

Planning is done, and the next steps are the sandbox itself (`docs/architecture.md` §11). The build will be split into parallel agent tasks in waves, each in its own worktree ([0031](0031-work-in-worktrees-merge-locally.md)). Architecture §11 gives an order, but not what each task may touch, what it must deliver, or which tasks can run at once. Parallel branches that edit the same files conflict, as the shared handoff files did ([0033](0033-one-file-per-session-no-shared-files.md)).

## Decision

- **One spec per buildable component** in `docs/specs/<name>.md`, using one template: a `Status: <Draft|Ready|Building|Done>   Wave: <n>   Depends on: <list>` line, then Goal, Scope, Owns, Interface, Acceptance, Stress cases, Decisions and Open.
- **`docs/specs/README.md` is the task list:** one table row per spec, with its status, wave, dependencies and owned globs, in comma-separated cells.
- **`docs/specs/interfaces.md` holds the shared contracts** (plan JSON, entry point, wrapper calls, Compose names, allowlist and log formats, run folder), with concrete schemas.
- **Ownership is exclusive:** a task edits only the files its spec owns, and no file is owned by two specs.
- **Acceptance and stress items are one testable statement each**, and each becomes one bats test, written first ([0016](0016-test-first.md)). Hard requirements are referenced by number, not restated.
- **Open questions stay with the owner.** A spec can't be Ready while any remain.
- **Wave 0 removes the shared files** every branch edits (the `shared-files` spec, building 0033), before any parallel wave starts.
- **`scripts/check-specs.sh` enforces the structure**, run by `scripts/check-docs.sh`: template headings, README rows matching the specs, no overlapping owned globs, dependencies that exist with no cycles, waves after their dependencies, and no open questions past Draft.

## Consequences

- Specs can be turned straight into a task graph, and parallel tasks don't edit the same files.
- The README table is itself a file every status change edits, so it can conflict; whether to generate it is an open question in the `shared-files` spec.
- Owning whole files forces the runner into separate modules per spec (planning, step execution, the job loop), which is a design constraint, not only a planning one.
- Glob overlap is checked conservatively: two wildcard globs whose literal prefixes nest count as overlapping, even if no real file matches both.
- Specs that build on Proposed or unmerged decisions carry those as Open, so most specs stay Draft until the owner answers them.

## Alternatives considered

- **Keep only architecture §11's build order.** Not chosen: it has no ownership, interfaces or acceptance lists to hand to parallel agents.
- **GitHub issues per task.** Not chosen: specs version with the code and the checker can validate them offline.
- **Free-form specs with no checker.** Not chosen: the table must stay machine-readable, and overlap and cycles are easy to miss by eye.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-12-05: Proposed
- 2026-12-13: Accepted (by the repository owner, with the wave 0 and wave 1 specs)
