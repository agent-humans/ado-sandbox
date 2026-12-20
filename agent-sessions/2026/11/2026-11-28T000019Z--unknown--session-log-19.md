---
branch: unknown
worktree: unknown
base: unknown
head: unknown
agent: unknown
machine: unknown
status: merged
decisions: []
session: session-log-19
---

## Goal

Migrated from `docs/session-log.md` (decision 0033), entry 19 of 29:

### 2026-11-28: Session 4 on origin/main (docs Stop hook false positive in a fresh worktree; macOS)

## Done

*Merged in from `origin/main` (PR #1) on 2026-11-28. This session ran on a branch that split from local `main`; its decisions 0029 and 0030 were left out of the merged tree (they stay in git history, at commit 1de418a), because local `main`'s 0032 and 0034 record the same decisions. So 0029 and 0030 below mean `origin/main`'s records, not local `main`'s.*

- **Bug.** In a fresh Orca worktree on macOS, with no files changed, the docs Stop hook blocked with "progress.md is older than: .git scripts/... tests/...". Cause: `check-docs.sh` compared the modification time of every file with progress.md. A checkout writes files in path order, so later paths look newer; a worktree's `.git` is a file the `.git/*` exclusion missed; and ignored files (the coming `node_modules/`) would count too.
- **Fix,** chosen by the owner: decision 0029. In a git repository with commits, only files git reports as changed (different from `HEAD`, or untracked and not ignored) are compared. Otherwise the check scans every file, as before, with `.git` exempt.
- Test-first: 4 new cases in `check-docs-test.bats`. Red 3 of 4 (fresh checkout, `.git` file, ignored file); the fourth, "a changed committed file still counts", is a guard that passed before and after. Green 28/28, and `docs-hook-test.bats` 9/9. `check-red.sh --all`: all 8 files red without their artifacts. Full suite 114/114. `check-tests.sh --all` and `check-guards.sh` pass. shellcheck finds nothing in the new lines.
- **Found on macOS** (known issue 9): the vendored bats and `tests/run-all.sh` are committed without the executable bit, so the suite fails with "Permission denied" and `check-red.sh` counts that as red. The tests also need GNU `touch -d` and `sed -i`. Every result above came from an executable copy of bats and small `touch`/`sed` shims in the session scratchpad, outside the repo. The three baseline failures (`check-red` 26 and 28, `doctor` 76) came only from the executable bit.
- The failure hook logged two false entries from the baseline runs, before anything had changed: fresh checkout times made the artifacts look edited (known issue 3). Kept, as failures.md is append-only, with a `Lesson:` line.
- No shell writes to the repository.
- At the owner's request, `.vscode/settings.json` now associates `*.bats` with the `shellscript` language, so VS Code highlights tests as shell. Listed `.vscode/settings.json` in `docs/layout.md`, where it was missing. Editor config only: no artifact, test or decision record.
- **bats moved to pnpm.** Checking npm (0025 required it) found `bats-file` is an npm security holding package, npm's bats-core stops at 1.13.0, and npm's bats-support is a personal fork. Node 25+ also no longer bundles corepack. The owner chose GitHub tags through pnpm, with pnpm installed by itself: decision 0030 supersedes 0025.
- Docs first: decision 0030, the 0025 status line, the decisions index, `AGENTS.md` (Tests convention), architecture §4.5, the test-dependency decision row and §11 step 2, `docs/layout.md`, the test-first skill, and the stale terms (`vendor/bats`, `corepack`).
- Test-first: the new `tests/deps-test.bats` (9 tests, covering `package.json` and `pnpm-lock.yaml`), plus changes in the doctor (+3), check-red (+1), guards and check-docs tests. Red: 19 failures across 5 files. One red was a fault in my test (`git check-ignore` refuses paths inside pnpm's symlinks); the failure hook logged it, and it has a `Lesson:` line. A find-and-replace also dropped a space in the failure-hook tests' sample commands; fixed.
- Artifacts: `package.json` (pnpm@12.23.0; four `github:bats-core/...#tag` devDependencies), `pnpm-lock.yaml` (each package pinned to the same commit as the old `vendor/bats/VERSIONS`), `node_modules/` in `.gitignore`, `package.json` and `pnpm-lock.yaml` in `tests/artifact-paths.txt`, `run-all.sh` and `common.bash` on `node_modules`, `check-red.sh` (links `node_modules` into its copies; refuses when bats can't start), `check-guards.sh`, `doctor.sh` (node, pnpm, and a version-difference note), and the `check-docs.sh` exemption.
- Green: 127/127 through `tests/run-all.sh` (with the GNU shims), `check-red.sh --all` red for all 9 files, `check-tests.sh --all`, `check-guards.sh`, shellcheck clean on the changed scripts, and `pnpm install --frozen-lockfile` up to date. pnpm reused packages already in this Mac's pnpm store; the lockfile records the GitHub URLs and integrity hashes.
- **Shell writes:** `pnpm install` (writes `pnpm-lock.yaml`), `git rm -r vendor/bats` (decision 0030 deletes it), and `chmod +x` plus `git update-index --chmod=+x tests/run-all.sh`, because Edit and Write can't delete folders or set file modes.
- Not checked: Windows (pnpm's shim in Git Bash; `ln -s` in `check-red.sh`, which MSYS turns into a copy). Added to progress.md's awaiting-owner list.

## Verified and not verified

Not recorded separately in the session log. See Done.

## Failed attempts

The three entries of the retired `docs/failures.md`, which came in from this session with PR #1, unchanged:

- 2026-11-29 02:51Z · implementation · tests/check-docs-test.bats → scripts/check-docs.sh, scripts/docs-stale-terms.txt · env: /Users/akash/orca/workspaces/ado-sandbox/whelk/vendor/bats/bats-core/libexec/bats-core/bats: Permission denied
- 2026-11-29 02:51Z · implementation · tests/check-docs-test.bats → scripts/check-docs.sh, scripts/docs-stale-terms.txt · not ok 1 a minimal valid repository passes
  - Lesson: both entries are false: baseline runs in a fresh macOS worktree, before any artifact had changed. The failure rule (0021) uses timestamps, so fresh checkout times look like edits; the real causes were the vendored bats lacking the executable bit and BSD `touch`. See progress.md known issues 3 and 9.
- 2026-11-29 03:07Z · implementation · tests/deps-test.bats → package.json, pnpm-lock.yaml · not ok 4 node_modules is git-ignored
  - Lesson: a fault in the test, not the artifact. pnpm makes `node_modules/<package>` a symlink, and `git check-ignore` refuses paths inside a symlink ("beyond a symbolic link"). Check `node_modules` itself.

## Learned

See Done.

## Handoff

None: migrated from the session log, whose entries had no handoff of their own.

## Shell writes

See Done; none recorded otherwise.
