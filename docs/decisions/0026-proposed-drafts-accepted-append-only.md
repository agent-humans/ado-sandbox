# 0026. Proposed records are drafts; decided records are append-only

- **Date:** 2026-11-28
- **Area:** docs
- **Deciders:** Repository owner
- **Supersedes:** [0001](0001-record-architecture-decisions.md)

## Context

[0001](0001-record-architecture-decisions.md) made every record append-only from the moment it was added, and `scripts/check-docs.sh` enforces that for every committed record. During planning, that froze ideas that were still being refined. The testing chain went 0017 → 0018 → 0019 → 0025, and much of that was refinement, not reversal. Small fixes to drafts also needed addenda. The repository owner wants a clear line between drafts and decisions.

## Decision

- Decision records stay in `docs/decisions/`: one Markdown file per decision, numbered in order, started from `0000-template.md`, and listed in the index in `README.md`.
- **Every record has an explicit status.** The last line of its `## Status history` is one of `Proposed`, `Accepted`, `Rejected`, `Deprecated` or `Superseded by NNNN`. `scripts/check-docs.sh` fails a record without one.
- **Proposed records are drafts.** Their text may be revised, while the status history keeps its `Proposed` line. Agents may write and revise Proposed records, but only the repository owner moves a record out of Proposed.
- **Decided records are append-only.** Once a status other than `Proposed` is committed, the record's existing text is never edited or deleted. Status changes are appended to its status history. Corrections go in a dated addendum. A changed decision gets a new record that supersedes the old one.
- **No record is ever deleted, and numbers are never reused.** A dropped proposal is marked `Rejected`.
- **Enforcement:** `check-docs.sh` compares each changed record with its version at `HEAD`. If that version's last status is `Proposed`, any edit is allowed. Otherwise only added lines are allowed. Deleting a record always fails.

## Consequences

- Ideas can be refined in a Proposed record without a chain of superseding records.
- A decision is frozen at the commit that records it. That commit is the point the history starts from.
- A Proposed record's earlier wording is kept only in git history, not in the file.
- The append-only check now depends on the status line at `HEAD`. A record that was committed with a malformed status fails the explicit-status check first.

## Alternatives considered

- **Keep everything append-only (0001).** Rejected: too much churn while planning.
- **Make everything editable and rely on git history.** Rejected: agents read the files, not the history, so a decided record has to be trustworthy as it stands.
- **Keep drafts in a separate folder.** Rejected: the record would move when accepted, which breaks links, and numbering gets harder.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-11-28: Accepted
