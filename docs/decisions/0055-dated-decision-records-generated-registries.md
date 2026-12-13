# 0055. Name new decision records by date and slug, and generate the shared tables

- **Date:** 2026-12-12
- **Area:** docs
- **Deciders:** Repository owner
- **Supersedes:** none

## Context

Every branch that adds a decision edits the same shared registries: the index in `docs/decisions/README.md`, the summary table in `docs/architecture.md` §9, and the next sequential number. 0032 had to be renumbered from 0029, 0033 was picked after a collision, the planning decisions written as 0031–0047 were ported as 0037–0053, and the build-specs record moved from 0036 to 0054. [0033](0033-one-file-per-session-no-shared-files.md) removes the session files every branch edits, but left these registries open (progress.md "Awaiting" item 10). The build specs in `docs/specs/` ([0054](0054-build-specs-in-docs-specs.md), Proposed) add one more: the task table in `docs/specs/README.md`, whose Status column changes whenever a task starts or merges. The owner answered the shared-files spec's open questions on 2026-12-12.

## Decision

1. **New decision records are named by date and slug,** for example `docs/decisions/2026-12-12-proxy-per-run.md`, not by a sequential number. Existing numbered records keep their numbers and names. This record is the last numbered one, because the date-and-slug scheme starts only once the shared-files spec (wave 0) builds it.
2. **The decision index** in `docs/decisions/README.md` and **the summary table** in `docs/architecture.md` §9 are generated from the records by a script. No branch edits them by hand.
3. **The spec table** in `docs/specs/README.md` is generated from each spec's header.
4. **Only the coordinator changes a spec's Status,** at merge. Workers never edit Status.

## Consequences

- Two branches that each add a decision, or each add or change a spec, no longer conflict in a shared file; the generated tables are rebuilt after the merge.
- The shared-files spec builds the generator and the checks: `check-docs.sh` accepts dated names and fails when a generated table is out of date, and `check-specs.sh` checks the generated spec table.
- Records are cited by file name rather than a short number once dated records exist, which is longer to write.
- Until the shared-files spec is built, the tables are still edited by hand, and the next decision before then would take the next number.

## Alternatives considered

- **Assign the number when merging.** Not chosen: the merge step has to edit every link to the record, which is the renumbering this decision removes.
- **Keep sequential numbers and hand-edited tables.** Not chosen: it caused every collision listed above.
- **Let workers set Building when a task starts.** Not chosen: a status edit on a build branch is one more shared edit; the coordinator changes Status at merge.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-12-12: Accepted

## Addendum 2026-12-12

Correction: "This record is the last numbered one" in Decision 1 is a slip. As the Consequences say, a decision recorded before the shared-files spec builds the date-and-slug scheme still takes the next number; [0056](0056-local-service-connections-for-az.md) did. The last numbered record is the last one recorded before that spec merges. This addendum changes nothing in the decision.
