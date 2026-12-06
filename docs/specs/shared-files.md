# Shared files

Status: Draft   Wave: 0   Depends on: -

## Goal

Remove every file that each branch has to edit, so the wave 1 specs can be built in parallel worktrees and merged without conflicts. Build decision 0033 (one file per session, issues and owner questions as one file each, current state generated) and settle progress.md "Awaiting the repository owner" item 10 (the decision index, the architecture §9 table and sequential decision numbers) once the owner decides it.

## Scope

In:

- `agent-sessions/` session files, and the migration of every `docs/session-log.md` entry into them.
- `scripts/session.sh` with `new`, `recent [--branch <name>]` and `check`, as decision 0033 describes.
- Splitting `docs/progress.md` into `docs/issues/<slug>.md` and `docs/awaiting/<slug>.md`; deleting `docs/progress.md`, `docs/session-log.md` and `docs/failures.md`; adding their names to the stale terms.
- Moving the failure hook's output into the session file's "Failed attempts" section.
- Replacing the progress check in `check-docs.sh` with `session.sh check`; the SessionStart and Stop hooks; the `check-guards.sh` entries.
- Whatever the owner decides for item 10 (Open 1), for decision records and for the `docs/specs/README.md` table (Open 2).
- The `AGENTS.md` "Every session" section, `CLAUDE.md`, and the session, failure and decision rules in the update-docs, test-first and verify-change skills.

Out: the spec checker `scripts/check-specs.sh` (already built by decision 0036's change); all sandbox code (every other spec).

## Owns

- `agent-sessions/**`
- `scripts/session.sh`
- `tests/session-test.bats`
- `docs/issues/**`
- `docs/awaiting/**`
- `docs/progress.md`
- `docs/session-log.md`
- `docs/failures.md`
- `docs/decisions/README.md`
- `scripts/check-docs.sh`
- `tests/check-docs-test.bats`
- `tests/helpers/docs.bash`
- `scripts/check-guards.sh`
- `tests/guards-test.bats`
- `scripts/docs-stale-terms.txt`
- `.claude/settings.json`
- `.claude/hooks/failure-hook.sh`
- `tests/failure-hook-test.bats`
- `.claude/hooks/docs-hook.sh`
- `tests/docs-hook-test.bats`
- `CLAUDE.md`
- `AGENTS.md`
- `.claude/skills/update-docs/SKILL.md`
- `.claude/skills/test-first/SKILL.md`
- `.claude/skills/verify-change/SKILL.md`

## Interface

- `scripts/session.sh new` creates `agent-sessions/YYYY/MM/<UTC time>--<branch>--<session id>.md` with the frontmatter and sections from decision 0033, prints its path, exits 0. It refuses (exit 1) when the branch already has an uncommitted session file for this session id.
- `scripts/session.sh recent [--branch <name>]` prints the latest handoffs from `agent-sessions/` on every local branch (`git log --all`), newest first, then the open `docs/awaiting/` and `docs/issues/` items by title. Exit 0.
- `scripts/session.sh check` exits 0 when the branch has no changes compared with `main`, or adds a filled-in session file whose `head` matches; otherwise exit 1 with the reason on stderr. Git decides what changed.
- Exit codes: 0 OK, 1 check failed, 2 usage error.
- The output of `recent` is plain text, one item per line, so agents other than Claude Code can read it.

## Acceptance

1. `session.sh new` creates a file at the 0033 path whose frontmatter has `branch`, `worktree`, `base`, `head`, `agent`, `machine`, `status`, `decisions`, and whose body has the sections Goal, Done, Verified and not verified, Failed attempts, Learned, Handoff, Shell writes.
2. `session.sh recent` lists a session file committed only on another local branch.
3. `session.sh recent` lists each file in `docs/awaiting/` and `docs/issues/` by its title.
4. `session.sh check` fails on a branch that changes a file without adding a session file.
5. `session.sh check` passes when the branch adds a filled-in session file whose `head` matches.
6. `session.sh check` fails when the session file's `head` doesn't match the branch.
7. A failed green test run writes a line in the current session file's "Failed attempts" section, not in `docs/failures.md`.
8. `check-guards.sh` fails when the SessionStart `session.sh recent` hook or the Stop `session.sh check` hook is missing from `.claude/settings.json`.
9. `check-docs.sh` no longer has a progress check, and passes in a repository with no `docs/progress.md`.
10. After migration, `docs/progress.md`, `docs/session-log.md` and `docs/failures.md` don't exist, and each name is in `scripts/docs-stale-terms.txt`.
11. Every entry of the old `docs/session-log.md` exists as one file in `agent-sessions/`.
12. Two branches that each add a session file, an issue and an awaiting item merge into `main` without a conflict.
13. Whatever Open 1 settles: two branches that each add a decision record merge into `main` without a conflict, and `check-docs.sh` passes after the merge.

## Stress cases

1. A branch name with `/` (for example `aka5h2017/specs`) gives a valid session file name.
2. `session.sh check` in a detached HEAD or a repository with no `main` fails with a clear message, not a crash.
3. `session.sh recent` with no session files anywhere prints "no sessions yet" and exits 0.
4. Two sessions on the same branch in the same minute get different file names.
5. A session file edited after it was committed by another session fails `check`.
6. A worktree's `.git` file (not a folder) is handled by every command.
7. CRLF line endings in a session file's frontmatter still parse.

## Decisions

- [0033](../decisions/0033-one-file-per-session-no-shared-files.md)
- [0026](../decisions/0026-proposed-drafts-accepted-append-only.md)
- [0031](../decisions/0031-work-in-worktrees-merge-locally.md)
- [0036](../decisions/0036-build-specs-in-docs-specs.md) (Proposed)

## Open

1. **Shared registries (progress.md "Awaiting" item 10).** How do new decision records avoid conflicts: generate `docs/decisions/README.md` and the architecture §9 table from the records, name new records by date and slug instead of a number, or assign the number when merging?
2. **The spec table is a shared registry too.** Should `docs/specs/README.md` be generated from the spec headers (with `check-specs.sh` only checking it), so a status change touches one file?
3. **Who changes a spec's status?** Proposed: only the coordinator, in the spec file and the README row together, at merge. Build branches edit neither. Confirm.
4. **Ordering with PR #2** (`aka5h2017/audit-agent-text-structure`), which also changes `check-docs.sh`, the hooks, `AGENTS.md` and the skills, and adds its own append-only log rules. Should this spec wait for PR #2, or PR #2 for this?
5. **Renumbering `repo-status-review`.** Its records 0031-0047 collide with local `main`'s 0031-0035. Does Open 1's scheme apply to them when they merge?
