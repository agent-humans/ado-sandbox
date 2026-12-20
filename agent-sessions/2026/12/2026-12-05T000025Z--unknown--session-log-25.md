---
branch: aka5h2017/specs
worktree: unknown
base: unknown
head: unknown
agent: unknown
machine: unknown
status: merged
decisions: []
session: session-log-25
---

## Goal

Migrated from `docs/session-log.md` (decision 0033), entry 25 of 29:

### 2026-12-05: Session 6 (build specs: decision 0036, Proposed)

## Done

- Dispatched by the Orca coordinator to draft build specs for parallel agent waves. Branch `aka5h2017/specs`, reset to local `main` (e58af62) before the first edit; not merged into `main` (the task asked for a PR instead), and nothing pushed except the PR branch.
- Docs: `docs/specs/README.md` (task table: 11 specs, waves 0-3), `docs/specs/interfaces.md` (12 sections of shared contracts), and specs `shared-files` (wave 0, builds 0033 and asks progress.md "Awaiting" item 10), `sandbox-image`, `egress-proxy`, `runner-plan`, `fixtures` (1), `compose-network`, `runner-exec`, `host-wrapper`, `toolchain-args` (2), `pipeline-mode`, `host-wrapper-ps1` (3). Decision record 0036 (Proposed), the decisions index, architecture §9 and §11, `AGENTS.md` (one index row, now 100/100 lines), `docs/layout.md`, the update-docs skill (one enforcement bullet).
- Adjusted from the suggested set: dependsOn ordering and matrix expansion moved to `runner-plan` (they decide what `--plan` shows, and owning whole files can't split them); `runner-exec` runs one job (`run-job.py`), and `pipeline-mode` owns the job loop; `toolchain-args` is wave 2 (it only needs the image), and the `Dockerfile` calls its installers through a hook so the two specs don't share a file.
- Built on `main`'s accepted design. The unmerged `repo-status-review` decisions (0031-0047 there, which collide with `main`'s 0031-0035) are cited as `RSR-NNNN (pending merge)`, and everything depending on them is under Open. Proposed 0014 is also cited as Proposed (pipeline-mode Open 1).
- Test-first: `tests/check-specs-test.bats` (23 tests) red with no script, then `scripts/check-specs.sh` green; four new `check-docs-test.bats` tests (wiring and spec links) red, then `check-docs.sh` green. `check-red.sh` proves both files red. ShellCheck (SC2016) flagged intended Markdown backticks in my test strings and in one `sed` in `check-specs.sh`; disabled with a reason (file-wide in `check-specs-test.bats`, one line elsewhere).
- Not verified: Windows, Docker (no sandbox code changed). Full suite 187/187 with `bash tests/run-all.sh`, because `tests/run-all.sh` isn't executable in git (new known issue 9).
- **Shell writes:** `git reset --hard main` on this new branch (it pointed at an older commit with nothing of its own), `chmod +x scripts/check-specs.sh`, and `pnpm install --frozen-lockfile --offline` (local store only, no download).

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
