# Generated tables may conflict on merge; gen-registries.sh clears the conflict

- **Date:** 2026-12-20
- **Area:** docs
- **Deciders:** Repository owner
- **Supersedes:** none
- **Summary:** Merging generated tables: conflicts stay inside the generated blocks, and `scripts/gen-registries.sh` clears them; no merge driver

## Context

[0055](0055-dated-decision-records-generated-registries.md) generates the decision index, the architecture §9 summary and the spec table, and `scripts/check-docs.sh` fails while a block is out of date. So every branch that adds a record or a spec regenerates the block, and two such branches insert rows at the same place, the end of the block. Git reports that as a conflict. The shared-files spec's Acceptance 13 said such branches "merge into `main` without a conflict", which can't be met as written.

While building the spec, three ways out were weighed: git's built-in `merge=union` on the files that hold the tables; moving each table into a file of its own and using `merge=union` there; or accepting the conflict and letting the generator clear it. A test on GitHub (throwaway pull requests, since closed and deleted) showed that **GitHub's merge ignores `merge=union`**: the second pull request became conflicting after the first merged, although a local `git merge` with the same `.gitattributes` merged cleanly. The owner merges pull requests through GitHub, so neither union option removes the conflict there.

## Decision

1. **No merge driver.** The generated blocks stay where 0055 puts them, and `.gitattributes` gets no merge rule for them.
2. **A merge of two branches that each changed a block conflicts only inside the generated blocks.** `scripts/gen-registries.sh` rewrites everything between the markers, conflict markers included, so running it clears the conflict. It refuses a file with a conflict outside its block, which a person resolves.
3. **Before a pull request is merged** after `main` gained a record or a spec, the branch merges `main` in its worktree, runs `bash scripts/gen-registries.sh`, commits and pushes. Local merges into `main` do the same on the merge.
4. The shared-files spec's Acceptance 13 reads: two branches that each add a dated record conflict only inside generated blocks when merged; `gen-registries.sh` clears every conflict marker, and `check-docs.sh` passes after it.

## Consequences

- Nothing moves: the tables stay in `docs/decisions/README.md`, `docs/architecture.md` §9 and `docs/specs/README.md`, and no file outside the shared-files spec changes.
- Parallel branches that each add a record or a spec still need one local step before the second one merges: merge `main`, regenerate, push. GitHub's "Update branch" button can't do it.
- A conflict in prose next to a block is never resolved silently: the generator refuses it.

## Alternatives considered

- **`merge=union` on the files that hold the tables.** Rejected: GitHub ignores it, and locally it would concatenate two branches' edits to the same prose without a conflict.
- **Each table in a file of its own, with `merge=union`.** Rejected: safe locally, but GitHub ignores it too, so it would change where the tables live for no gain on the owner's merge path.
- **A custom merge driver.** Rejected: it needs `git config` in every clone, and GitHub doesn't run it.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-12-20: Accepted
