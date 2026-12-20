---
branch: aka5h2017/port-planning-decisions
worktree: land-merges
base: unknown
head: unknown
agent: unknown
machine: macOS
status: merged
decisions: []
session: session-log-24
---

## Goal

Migrated from `docs/session-log.md` (decision 0033), entry 24 of 29:

### 2026-12-12: Port the planning decisions onto `main` (macOS, worktree `land-merges`, branch `aka5h2017/port-planning-decisions`)

## Done

- **Task:** the owner asked for all pending work to be landed. The two "2026-11-28: Session 5" entries above were written on the local branch `repo-status-review`, on top of PR #1 (1de418a), where the new decisions were numbered 0031–0047. They are ported here with **every number shifted by 6** (0031–0047 → 0037–0053), so they follow PR #2's 0036. The entries above already use the new numbers.
- **`planning-decisions`** (worktree `planning-port`) holds only cb56773, the old reconciliation merge, which the task said to skip. Nothing else was on it, so nothing came from it.
- **How:** a copy of `repo-status-review` was rewritten with `git filter-branch` (a tree filter renaming `docs/decisions/0031`–`0047` and replacing those numbers in `.md` and `.txt` files; a message filter for the commit messages), then its 3 commits were cherry-picked onto `main` after PR #2. The base had no 0031–0047 text, so only incoming text changed.
- **Conflicts:** AGENTS.md (kept `main`'s ShellCheck, tests and Biome lines, with the 0030 link to `main`'s Biome record; took the incoming Python and jobs-and-mounting lines), README (incoming Python line, `main`'s test-suite line), the test-first and verify-change skills (incoming runner paths, both architectures and per-job isolation; `main`'s `check-shell.sh` and Biome line and `package.json` artifact line), the decisions index and architecture §9 (both; dropped PR #1's 0029 and 0030 rows, which aren't in `main`'s tree), architecture's "Where tests run" paragraph and §11 (incoming, except `main`'s step 2), stale terms (incoming, minus `corepack`, which `main`'s docs still name), progress.md and this log (both).
- **0014** stays **Rejected**, as the owner recorded on 2026-11-28 (0038 says "Supersedes: none (rejects the Proposed 0014)"). A dropped proposal becomes Rejected under 0026, so it isn't changed to Superseded.
- **Flowed into the checks** (test first, 3 new and 2 changed cases in `tests/check-conventions-test.bats`, red for the right reason, then `scripts/check-conventions.sh`): the no-installs rule now covers every file under `sandbox/` and `bin/run-pipeline.py` (0039; it named `sandbox/run-pipeline.py`), and `compose.yaml` must not bind-mount `/__w/1/s` and must mount `/__w/_ci/source` read-only (0040; it required a mount at `/__w/1/s`). One new case first passed because another rule named the same file; it now asserts the install message.
- progress.md: "Awaiting" drops the settled §10 questions and Proposed 0014 and keeps the workspace-folder question; macOS environment from `doctor.sh` (every tool ok, Docker 29.10.1 through Colima, compose 5.8.1, pyyaml 6.0.4), and "should macOS be a supported dev host?" stays open.
- **Shell writes:** the filter-branch rewrite and conflict resolution with a small Python script that picks sides of each conflict block, because Edit can't resolve that many conflict blocks across a cherry-pick; the smaller conflicts and every other edit used Edit.

## Verified and not verified

Not recorded separately in the session log. See Done.

## Failed attempts

None recorded in this entry.

## Learned

See Done.

## Handoff

None: migrated from the session log, whose entries had no handoff of their own.

## Shell writes

See Done; none recorded otherwise.
