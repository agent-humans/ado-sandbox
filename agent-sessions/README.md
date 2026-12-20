# Agent sessions

One file per agent session, so no file is edited by every session or branch ([decision 0033](../docs/decisions/0033-one-file-per-session-no-shared-files.md)). A session file is committed in the session's worktree, with its change, and merged with its branch. A session edits only its own file; once another session has committed a file, nobody else edits it (`scripts/session.sh check` fails a branch that changes a session file already on `main`). These files are history, like decision records: `scripts/check-docs.sh` doesn't check them for stale terms or links.

## Commands

`scripts/session.sh` does the routine work, so agents other than Claude Code can follow the same steps. Exit codes: 0 OK, 1 check failed, 2 usage error.

| Command | Does |
| --- | --- |
| `bash scripts/session.sh new` | Creates this session's file, filled in from git and the environment, and prints its path. Refuses while the branch already has an uncommitted file for this session id |
| `bash scripts/session.sh recent [--branch <name>]` | Prints the latest handoffs (with their failed attempts) from `agent-sessions/` on every local branch, newest first, then the open `docs/awaiting/` and `docs/issues/` items by title. Plain text, one item per line. A SessionStart hook runs it |
| `bash scripts/session.sh head` | Sets `head` in this session's file to the current commit |
| `bash scripts/session.sh check` | Passes when the branch has no changes compared with `main`, or adds a filled-in session file whose `head` matches. A Stop hook runs it (`--hook stop`), and so does the verify-change merge gate |

The session id comes from `CI_SANDBOX_SESSION_ID`, then `CLAUDE_CODE_SESSION_ID`; without either, `new` makes one up.

## Finishing a session

1. Fill in every section; write `None.` where there is nothing. No `<!-- fill in` placeholder may remain.
2. Commit the work.
3. Run `bash scripts/session.sh head`, then commit the session file.

`head` matches when it is the current commit or one of its ancestors, and nothing outside `agent-sessions/` differs between `head` and the working tree (uncommitted and untracked files included). So the Stop hook blocks, once per turn, while work is uncommitted.

## Format

Path: `agent-sessions/YYYY/MM/<UTC time>--<branch>--<session id>.md`, for example `agent-sessions/2026/12/2026-12-20T011835Z--aka5h2017-wave0-shared-files--28afaded.md`. The time is `YYYY-MM-DDTHHMMSSZ`. In the branch and the session id, any character other than a letter, digit, `.`, `_` or `-` becomes `-`, so `aka5h2017/specs` is written `aka5h2017-specs`; the frontmatter keeps the real name.

```text
---
branch: <branch name>
worktree: <worktree folder name>
base: <merge base with main when the session started>
head: <the commit the handoff describes>
agent: <claude-code, or another agent's name>
machine: <OS and architecture>
status: merged | handoff | abandoned
decisions: [<records this session added or changed>]
session: <session id>
---

## Goal
## Done
## Verified and not verified
## Failed attempts
## Learned
## Handoff
## Shell writes
```

- **Failed attempts:** failed implementation attempts only, one line each, as decision [0021](../docs/decisions/0021-failures-are-implementation-failures.md) scopes them: failed green test runs, abandoned approaches, requirements that couldn't be met. `.claude/hooks/failure-hook.sh` adds failed green runs; add the rest with `bash .claude/hooks/failure-hook.sh note "<requirement or test>" "<what was tried and why it failed>"`. A failure that teaches something gets an indented `- Lesson:` line.
- **Handoff:** where the work stands and the next step. Its first line is what `recent` shows.
- **Shell writes:** every repository file changed through a shell command rather than Edit or Write, and why.

## Migrated entries

The files named `--unknown--session-log-NN.md` are the 29 entries of the retired `docs/session-log.md`, one file each, in their original order (`NN`, which is also the seconds of their time). Their Done section is the entry's text unchanged; the 3 entries of the retired failures log are in entry 19's Failed attempts. The frontmatter has the branch, worktree and machine where the entry names them, and `unknown` elsewhere; the commits weren't recorded then.
