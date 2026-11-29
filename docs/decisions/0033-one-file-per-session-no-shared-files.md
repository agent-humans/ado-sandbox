# 0033. One file per session; no file that every session edits

- **Date:** 2026-11-28
- **Area:** docs
- **Deciders:** Repository owner
- **Supersedes:** [0024](0024-session-handoff-structure.md), [0021](0021-failures-are-implementation-failures.md), [0032](0032-git-decides-what-changed.md)

## Context

[0024](0024-session-handoff-structure.md) gave every session one shared handoff, `docs/progress.md`, rewritten at the end of each session, plus a shared append-only `docs/session-log.md`. [0021](0021-failures-are-implementation-failures.md) added a shared append-only `docs/failures.md`. That worked for one agent at a time. The repository now runs several agent sessions at once, each in its own worktree ([0031](0031-work-in-worktrees-merge-locally.md)), and agents keep running into the same problems:

- Every branch rewrites progress.md, so every merge conflicts on it. On 2026-11-28 one branch was merged with `main` twice, resolving progress.md by hand each time.
- A session's copy goes stale when another session merges, and "the present" depends on which branch you're on.
- Appending to a shared log puts every branch's entry in the same place, which also conflicts.
- Freshness checks on one shared file kept giving false alarms ([0032](0032-git-decides-what-changed.md) fixed the timestamps, but not the shared file).

The repository owner decided that no file should be shared by every session, and that session history lives in this repository, for this repository only.

## Decision

**No file that every session or parallel branch has to edit.** Each piece of handoff state gets its own file, so parallel branches only ever add, change or delete their own files.

- **Session files.** Each agent session writes one file, `agent-sessions/YYYY/MM/<UTC time>--<branch>--<session id>.md`, at the root of this repository. It has YAML frontmatter (`branch`, `worktree`, `base` and `head` commits, `agent`, `machine`, `status`: `merged`, `handoff` or `abandoned`, `decisions`) and fixed sections: Goal, Done, Verified and not verified, Failed attempts, Learned, Handoff, Shell writes. It is committed in the session's worktree, with the change, and merged with its branch. A session only edits its own file; once committed, other sessions never edit it.
- **Failed implementation attempts** go in the session file's "Failed attempts" section, written by the failure hook and by hand, with the same scope as 0021 (failed green runs and abandoned approaches, not every failed command). `docs/failures.md` is retired.
- **Known issues** are one file each, `docs/issues/<slug>.md`. **Questions for the repository owner** are one file each, `docs/awaiting/<slug>.md`. The names are slugs, not numbers, so parallel branches can't pick the same one. An item is closed by deleting its file in the commit that resolves it; git keeps the history.
- **Current state is generated, not stored.** Environment (`scripts/doctor.sh`), branches and worktrees (`git`), and test results (`tests/run-all.sh`) are printed on demand, not kept in a file.
- **`scripts/session.sh`** does the routine work, so agents other than Claude Code can follow the same steps:
  - `new`: creates this session's file, filled in from git and the environment;
  - `recent [--branch <name>]`: shows the latest handoffs from `agent-sessions/` on **every local branch** (`git log --all`), so unmerged worktrees are visible, plus the open `docs/awaiting/` and `docs/issues/` items;
  - `check`: a branch with changes compared with `main` must add a filled-in session file whose `head` matches. It uses git to decide what changed, as 0032 does.
- **Enforcement.** A SessionStart hook runs `session.sh recent`; a Stop hook and the verify-change merge gate run `session.sh check`; `check-guards.sh` requires both. This replaces the progress check in `check-docs.sh` (0023, 0032). `CLAUDE.md` stops importing `docs/progress.md`.
- **Migration:** the session-log entries become one file each under `agent-sessions/`; progress.md is split into `docs/issues/` and `docs/awaiting/` files; then progress.md, session-log.md and failures.md are deleted and their names added to the stale terms. Until that is built, test first, the 0024 and 0021 rules stay in force.

## Consequences

- Parallel sessions and branches never conflict on handoff files. A merged branch brings its own history with it, and an abandoned branch takes its history with it.
- A new session reads the latest handoffs and the open items, instead of one long file. Unmerged work in other worktrees is visible through `session.sh recent`.
- More files: one per session, issue and question. Finding things depends on `session.sh` and on consistent frontmatter.
- `session.sh` and the hooks are new artifacts, built test first. `agent-sessions/` is history, like decision records, so it needs no tests.
- **Not covered here: the other shared registries.** The decision index (`docs/decisions/README.md`), the summary table in `docs/architecture.md` §9 and sequential decision numbers are also edited by every branch that adds a decision; 0032 had to be renumbered from 0029 because of it. They need their own decision, which goes to the repository owner.

## Alternatives considered

- **Keep progress.md and resolve the conflicts by hand.** Rejected: agents keep running into the same conflicts.
- **A separate `agent-sessions` repository**, shared by all projects. Rejected by the repository owner: sessions belong to this repository only, and versioning them with the code means they merge with their branch.
- **A shared log with one line per session.** Rejected: any shared file conflicts when sessions run in parallel.
- **GitHub issues for known issues and owner questions.** Not chosen: the files version with the code, and work offline.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-11-28: Accepted
