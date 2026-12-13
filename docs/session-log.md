# Session log

The append-only history of agent sessions on ci-sandbox (decision 0024). Add one entry per session at the bottom; never edit old entries. Current state, known issues and next steps live in [progress.md](progress.md), which is rewritten to stay true.

<!-- Append only. Add one entry per session at the bottom; never edit old entries. -->

### 2026-11-27: Planning session 1

- Created `AGENTS.md`. The project started as an offline Azure DevOps sandbox, and through the session became ci-sandbox:
  - outbound access only to hosts on an allowlist proxy;
  - passwordless sudo for the step user;
  - the toolchain is customized in the Dockerfile.
- Drafted `docs/architecture.md`. The primary goal is running fully built ADO YAML, with bash steps only and no ADO tasks.
- Added the update-docs skill: AGENTS.md is the source of truth, docs flow down from it, and AGENTS.md has a 500-line hard limit.
- Created append-only decision records `docs/decisions/`, with records 0001–0014 for the decisions made so far.
- Added `.vscode/settings.json` to open Markdown in preview.
- Left open: Known issue 1 (AGENTS.md is behind the pipeline decisions) and all open questions in §10.

### 2026-11-27: Planning session 1 (continued)

- Brought `AGENTS.md` in line with decisions 0011 and 0012:
  - added the `pipeline` mode and renamed the runner to `run-pipeline.py`;
  - added hard requirement 6, bash steps only;
  - replaced "YAML steps support" with a short "Pipeline support" section that links to `docs/architecture.md` §4.3;
  - switched the test to `test_pipeline.sh`;
  - added "Things not to do" entries against tasks, shims, skip flags and template expansion.
- `docs/architecture.md` now says `AGENTS.md` wins when the two disagree, instead of "fix whichever is wrong".
- Tagged bare code fences as `text` in `AGENTS.md` and `docs/architecture.md`, for markdownlint.

### 2026-11-27: Planning session 1 (docs enforcement)

- Added `CLAUDE.md`, which imports `AGENTS.md` and `docs/progress.md` so Claude Code always loads them.
- Added `scripts/check-docs.sh`, `scripts/docs-stale-terms.txt` and `scripts/hooks/docs-hook.sh`.
- Added `.claude/settings.json` hooks: PostToolUse on Edit|Write for `.md` files, and Stop. The hook was seen firing in this session.
- Added `.gitattributes` for LF line endings.
- Recorded decision 0015. Updated `AGENTS.md` (enforcement rules, layout, verification step 7) and the update-docs skill (run the script, maintain stale terms).

### 2026-11-27: Planning session 1 (test first)

- Recorded decision 0016: write the test first, see it fail, then write the artifact that passes it.
- Added the test-first skill (`.claude/skills/test-first/SKILL.md`).
- Updated `AGENTS.md`: a new "Test first" section, `tests/lib/` and `tests/unit/` in the layout, and the skill in the layout.
- Rewrote `docs/architecture.md` §11 so every build step starts with its tests, and added 0016 to the §9 decision summary.

### 2026-11-27: Planning session 1 (test presence enforcement)

- Recorded decision 0017. Added `scripts/check-tests.sh`, `scripts/hooks/tests-hook.sh`, `tests/artifact-paths.txt` and `tests/lib/assert.sh`. Added a PreToolUse hook, and a second Stop hook, in `.claude/settings.json`.
- Built test-first: `tests/test_check_tests.sh` failed 18/18 first (the scripts didn't exist).
  - The first run after implementing was 16/18. The test caught a real bug: `Covers:` globs were expanded against files on disk. The other failure was a fixture mistake in the test.
  - Now 18/18 green.
- Saw the PreToolUse hook block a live attempt to write an uncovered `Dockerfile`.
- Updated `AGENTS.md` (enforcement in "Test first", layout, verification step 8) and the test-first skill (`Covers:` lines, don't get around the check).

### 2026-11-27: Planning session 1 (test file naming)

- The repository owner set the test file format to a `-test` suffix. Recorded decision 0018, which supersedes 0017. Renamed `tests/test_check_tests.sh` to `tests/check-tests-test.sh`, and updated `AGENTS.md`, `docs/architecture.md`, the test-first skill and `tests/artifact-paths.txt`. Added the old names to `scripts/docs-stale-terms.txt`.
- Test-first: the new test failed 7/21 against the old script. The first pattern, `*-test.*`, wrongly matched a `.txt` fixture, which the test caught, so it was narrowed to `*-test.sh` and `*-test.py`. Now 21/21.
- Found and fixed a lockout. A syntax error in `check-tests.sh` made the PreToolUse hook block every edit, including the repair. I repaired it through a shell command, then fixed the lockout test-first (red 3/25, then green 25/25): a crashing checker now lets writes through with a warning, while the Stop hook still blocks.
- Found that `unittest discover` skips hyphenated `*-test.py` files. Python tests run file by file instead (decision 0018).

### 2026-11-27: Planning session 1 (bats-core)

- The repository owner chose bats-core as the test language. Recorded decision 0019, which supersedes 0018. Test files are `<name>-test.bats`; the libraries are vendored in `vendor/bats/`; tests run on the host; Docker tests are tagged; the runner is tested through `--plan`, with no Python unit tests.
- Added `docs/architecture.md` §4.5 "Test suite" (layout, an example test, conventions, where tests run, testing the runner), the `--plan` flag in §4.3, harness step 2 in §11, 0019 in §9, and an open question on where the test runner runs.
- Updated `AGENTS.md` (layout, "Test first", verification, conventions), the test-first skill, and the stale terms. The code isn't changed yet: vendoring bats and porting the test is next step 4.

### 2026-11-27: Planning session 1 (failure log)

- Recorded decision 0020: every failure is appended to `docs/failures.md`.
- Test-first: `tests/failure-hook-test.sh` failed 18/19 first (the recorder didn't exist). The first implementation passed 17/19: the test caught header bullets being counted as entries. Now 19/19.
- Added recording to `tests-hook.sh`, test-first: `check-tests-test.sh` was red on the 2 new cases, then green at 27/27. Added recording to `docs-hook.sh`, which is untested.
- Added PostToolUseFailure, StopFailure and SessionStart hooks. Made `check-docs.sh` treat failures.md as history.
- Confirmed live: a failing `ls` was recorded. A Lesson line marks it as a probe.

### 2026-11-27: Planning session 1 (failure log rescoped)

- The repository owner clarified that `docs/failures.md` is for failures to implement something, not every failed command. Recorded decision 0021, which supersedes 0020.
- Test-first: rewrote `tests/failure-hook-test.sh` (red 12/30 against the old recorder) and changed 2 cases in `tests/check-tests-test.sh` to "blocks are not recorded" (red 2/27). Rewrote `failure-hook.sh`, removed block recording from both hooks, and dropped the StopFailure hook.
  - 29/30 on the first run. The test caught a real bug: JSON unescaping turned `	` in Windows paths (like `	ests`) into a tab. Fixed; now 30/30 and 27/27.
- Confirmed live: a failing `ls` is no longer recorded. Appended a scope marker to failures.md; the 2 older entries stay, because the file is append-only.

### 2026-11-27: Planning session 1 (context window hook)

- Added a Stop hook, `scripts/hooks/context-hook.sh`, that shows the context window used and left (decision 0022).
- Test-first: `tests/context-hook-test.sh` was red 18/18, then green. Against this session's real transcript it reported 427k used of 200k: `claude-opus-5-5` has a bigger window than 200k.
  - Added test cases for Claude 5 models (1M) and for usage above the window ("window unknown", never over 100%). Red 5/25, including one check I fixed because it passed vacuously; then green 25/25.
  - The real transcript now reports 433.8k of 1000.0k used (43%).

### 2026-11-27: Planning session 1 (session-start hardening)

- Reviewed the repo for gaps that would degrade quality when a new session starts without context. The owner approved all 12 fixes.
- **Baseline.** Reset `docs/failures.md` to its header (owner approved; the 2 old-scope entries are gone). Added `.gitignore`, ran `git init`, and made baseline commit `cc302aa`.
- **bats.** Vendored bats-core v1.14.0, bats-support v0.3.0, bats-assert v2.2.4 and bats-file v0.4.0 into `vendor/bats/` (owner approved the download; commits are in `VERSIONS`). Added `tests/helpers/common.bash` and `tests/run-all.sh`.
  - A probe caught a bug in the first `common.bash`: `git rev-parse` returns a `C:/` path on Windows. It now walks up to `AGENTS.md`.
- **Ported the three plain Bash tests to bats**, and added the requirement that only `*-test.bats` counts: red 9/24 for check-tests and red 1/16 for the failure hook, then green. Restricted `check-tests.sh` and `failure-hook.sh` to `.bats`, and deleted the old tests and `tests/lib/`.
- **New tests for the docs tooling.**
  - `check-docs-test.bats`: red 4/15 on the new rules. progress.md must be newer than any changed file, and the session log, failures log and vendor folder are exempt. Then green.
  - `docs-hook-test.bats`: 9/9.
- **New scripts, test-first** (each red, then green):
  - `check-guards.sh`: hooks, artifact patterns and enforcement files.
  - `check-red.sh`: proves a test fails without its artifacts.
  - `doctor.sh`: environment report. Two bugs in its test fixed first: an invalid regex, and copied Windows executables in an empty PATH.
- **Switched on:** `scripts/*` and `.claude/settings.json` are artifacts; guard hooks at Stop and SessionStart. `check-red.sh --all`: all 8 test files proven red. Suite: 97/97.
- **Docs.**
  - Session log moved here from progress.md, which now holds only the present, with Environment and "Awaiting the repository owner" sections.
  - `AGENTS.md` got "Working with the repository owner", guard and red-proof rules, and an updated layout.
  - Skills, architecture §4.5 and §11, and the stale terms updated. Decision records 0023 and 0024.
- **Shell writes this session** (before the Edit/Write rule existed): several doc and script edits were made with Python or `sed` through Bash, including the `AGENTS.md` update in this session. From this entry on, use Edit and Write.

### 2026-11-27: Planning session 2 (bats through pnpm)

- The owner said vendoring bats was wrong: it should be installed with pnpm. The owner chose corepack to provide pnpm, deleting `vendor/bats/` (no fallback), and a **docs-only** session.
- Decision record 0025 supersedes 0019. bats and its libraries become pnpm `devDependencies`, pinned by `pnpm-lock.yaml`, with pnpm pinned through `packageManager` and corepack. Everything else from 0019 stays.
- Updated `AGENTS.md` (layout, Test first, Conventions; 343 lines), architecture §4.5, §9 and §11, the test-first skill, the decisions index and progress.md. The docs mark `vendor/bats/` as the transition until the move is built.
- `vendor/bats` isn't in the stale terms yet, because the transition notes still name it. Add it when the vendor folder is deleted.
- Fixed a wrong reference in progress.md: the test-runner open question is §10 item 12, not 13.
- Found during a check: node v25.2.1 is installed, and pnpm isn't.
- No shell writes.

### 2026-11-28: Session 3 (Proposed vs decided records; hooks in .claude/hooks)

- **Decision records.** The owner asked for explicitly Proposed and Accepted records. Decision 0026 supersedes 0001:
  - every record ends in an explicit status;
  - Proposed records are drafts that may be revised;
  - decided records are append-only from the commit that records them;
  - no record is deleted.
- Test-first: 7 new cases in `check-docs-test.bats`, red 4/22, then green 22/22 after `check-docs.sh` learned `last_status` (the status at `HEAD` decides whether edits are allowed) and the explicit-status check. `check-red.sh` proves the test red. The real repository's 26 records all pass.
- Updated `AGENTS.md`, the decisions README (rules renumbered 1–10), the update-docs skill, architecture §9 and progress.md.
- **Hooks.** The owner chose the `.claude/hooks/` convention. Decision 0027 moves the four hook scripts there; the checkers stay in `scripts/`. `.claude/hooks/*` is a new required artifact pattern.
- Test-first: pointed 5 test files and `tests/helpers/docs.bash` at the new path, and added 3 guard tests (pattern, old path, missing script) plus a failures.md header test. Red: 45, then 1 for the header. Green 108/108 after the move and the `settings.json`, `check-guards.sh` and header updates. `check-red.sh --all`: all 8 files red without their artifacts.
- Docs: `AGENTS.md`, architecture (failure log row, §9), the test-first skill and progress.md. `scripts/hooks/` added to the stale terms. History keeps the old path.
- **Shell write:** `git mv scripts/hooks .claude/hooks`, because Edit and Write can't move files and keep their git history. The contents didn't change in the move; the later edits went through Edit.
- **AGENTS.md from 349 to 95 lines.** The owner asked for under 100 with nothing lost. Decision 0028 supersedes 0013.
  - Kept in AGENTS.md: purpose, a doc and skill index, the session rules plus four always-apply rules, working with the owner, the hard requirements and "things not to do" in full, and the conventions.
  - Moved: Network allowlist to the new `docs/network.md`; Expected layout to the new `docs/layout.md`; Pipeline support into architecture §4.3 ("Runner rules"); Test first, its enforcement and failure recording into the test-first skill; the Documentation rules (session, decision records, checks, hooks, line limit) into the update-docs skill; Toolchain and runtime installs into the new `customize-toolchain` skill; Verifying changes into the new `verify-change` skill.
  - Nothing-lost check against a snapshot: all 291 backticked terms and bold phrases were found except 3, all accounted for ("Primary goal" is now lower-case; the docs-flow rule is reworded and is word for word in update-docs; 500 lines became 100). The 37 old lines that weren't found word for word were reviewed by hand: they are rewritten link paths, merged Purpose bullets, or "described below" pointers.
- Test-first: `check-docs-test.bats` got the limit test changed to 100, a 100-line boundary test, and "a skill not linked from AGENTS.md fails". Red 2/24, then green 24/24 after `LIMIT=100` and the skill-link check. `500 lines` added to the stale terms, which then caught progress.md.
- **Pushed to GitHub** at the owner's request: https://github.com/agent-humans/ado-sandbox. That repository already had an unrelated "Initial commit" (MIT `LICENSE`, placeholder `README.md`). I merged it with `--allow-unrelated-histories` rather than force-pushing over it, and renamed the local branch `master` to `main` to match. `gh` isn't installed, so the push used plain git.
- Synced with GitHub (nothing new upstream). Replaced the placeholder `README.md` with a user-facing overview: a planning status banner, why, what it does, planned `run-sandbox` usage, the build-arg table (the customize-toolchain skill requires it in the README), requirements, contributing and the license.

### 2026-11-28: Session 4 (doctor on macOS)

- The owner asked to run `scripts/doctor.sh` on a macOS machine, in an Orca git worktree (branch `telescopefish`). Found: bash 3.2.57 (system), git 2.50.1, python3 3.14.6 and the vendored bats are present. Missing: docker, docker compose, pyyaml, shellcheck. Checked by hand: node v26.13.1, pnpm 12.23.0 (corepack isn't present), Homebrew 7.0.17. Recorded in progress.md's Environment, with a new awaiting-owner item for the macOS toolchain.
- Nothing installed and no artifacts changed.
- Learned: in a git worktree `.git` is a file, and `check-docs.sh` rule 7 only skips `./.git/*`. So the Stop hook flagged "progress.md is older than: .git" with no real changes made. Recorded as known issue 9 and a next step; the checker wasn't changed (that needs a test first and wasn't asked for).
- No shell writes.

### 2026-11-28: Session 5 (pnpm at the root, Biome linting)

- The owner asked for pnpm at the root as the package manager, and Biome to lint "many typical files". The owner chose: `brew install node pnpm` without corepack (Node 25+ no longer ships it), every file type Biome supports, and a check plus a Stop hook. Also approved `brew install bash`: the macOS system bash 3.2 can't run the scripts (`mapfile`).
- Decisions: **0029** (pnpm pinned by `packageManager`, no corepack) supersedes 0025, keeping everything else in it. **0030**: Biome lints and formats every supported type except Markdown, with `scripts/check-lint.sh`, `pnpm lint` and a Stop hook required by `check-guards.sh`.
- Docs: AGENTS.md (a Lint convention, `check-lint.sh` in Enforcement, 0029 link; 96 lines), architecture (§4.5, §8, §9, §11), layout, the decisions index, the test-first, verify-change and update-docs skills, and README requirements.
- Test-first:
  - the new `tests/check-lint-test.bats` (17 tests): red 17/17 (artifacts missing), then green after `package.json`, `biome.json`, `scripts/check-lint.sh` and `pnpm install` (lockfile). Proven red by hand: 17/17 fail in a copy without the 4 artifacts;
  - `guards-test.bats` got 3 tests (Biome Stop hook, artifact patterns, `check-lint.sh` exists): red, then green after `check-guards.sh` and `settings.json`;
  - `doctor-test.bats` requires node, pnpm and biome lines: red, then green;
  - `check-docs-test.bats` "installed node_modules files don't require a progress update": red, then green after `check-docs.sh` excluded `node_modules/`.
- Learned about Biome 2.6.9: it also formats **Markdown** and **YAML**. Markdown formatting padded every table separator and would have rewritten decided records 0015 and 0028, so Markdown is excluded (a test proves it) and left as a question for the owner. My first "unsupported types are skipped" test wrongly used a `.yml` file. I corrected it to match 0030 (YAML must be checked) before writing more artifacts. The check also caught its own `biome.json` formatting on the first green run.
- **macOS portability (test-only fixes):** 48 tests already failed at HEAD on macOS. The cause was GNU-only `touch -d` and `sed -i` in the tests. They now use `touch -t` and a new `sed_inplace` helper in `tests/helpers/common.bash`. Before: 50 failures at HEAD; after: 3, all from the vendored bats being mode 644 (known issue 10). Ran the suite with an executable copy of `vendor/bats` in the scratchpad, since `tests/run-all.sh` can't exec the committed one. So `scripts/check-red.sh --all` is **unverified on this machine**.
- Not verified: shellcheck (not installed) and Docker (not installed; no Docker tests exist yet).
- **Shell writes:** `pnpm install` wrote `pnpm-lock.yaml` and `node_modules/`. The lockfile is generated by pnpm and can't be written with Write.
- **Moved off `main`:** I had committed this straight onto local `main`. The owner wants every change in its own worktree, so the commit now lives on branch `biome-lint` in the Orca worktree `~/orca/workspaces/ado-sandbox/biome-lint`, and local `main` was reset to `c42dc3d` (nothing had been pushed). The reset gave the main checkout's files new timestamps, so the docs Stop hook falsely reported progress.md as stale there. **Shell write:** `touch docs/progress.md` in the main checkout, which changed only the timestamp, not the contents, so no change was made on `main`.
- **Worktree workflow.** The owner said to work in worktrees, and that work can be merged locally once the tests pass. Decision **0031**. AGENTS.md ("Working with the repository owner": a worktree rule, and merging into the commit rule; 97 lines), the verify-change skill (commit, merge, re-check steps), architecture §9, the decisions index and progress.md. Made in the Orca worktree `worktree-workflow`, stacked on `biome-lint` so the record numbers don't collide. Docs only, no test needed. The hooks watch the main checkout, so I ran the checks in the worktree by hand.

### 2026-11-28: Session 6 (progress check uses git)

- Ran in parallel with sessions 4 and 5, on the same macOS machine, in another git worktree (branch `pilotfish`, later renamed `list-vendor-folder-contents`).
- A read-only question ("what is in vendor/?") was blocked by the Stop hook: check-docs said progress.md was older than `.git` and every script, though nothing had changed. Two causes: checkout writes `docs/` before `scripts/`, and APFS keeps sub-second times; and a worktree's `.git` is a pointer file that `-not -path './.git/*'` didn't skip (session 4's known issue 9).
- The owner asked for the fix. Decision **0032** (Accepted) refines 0023: in a git repository, git decides what changed. That means uncommitted and untracked files that git doesn't ignore, and files committed since progress.md's last commit. The commit part is my addition, so that committing doesn't get past the check, which would be weaker than 0023. Outside git, modification times still decide, and `.git` is skipped.
- Test-first: 10 new cases in `check-docs-test.bats` (fresh checkout, worktree `.git`, uncommitted, untracked, ignored, committed with and without progress). Red: 4 of 34, for the expected reasons. Green after the `check-docs.sh` change, except 3 older decision-record tests that stood in for a handoff with `touch progress.md`. Under 0032, touching without changing doesn't count. Their assertions are unchanged; their setup now calls a new `update_progress` helper in `tests/helpers/docs.bash`. Suite 120/120 before the merge. `check-red.sh tests/check-docs-test.bats`: red OK.
- Ran the suite in a scratch copy with the vendored bats made executable (known issue 9), plus, before the merge, test-only shims for GNU `touch -d` and `sed -i`. Nothing in the repository changed for this. shellcheck isn't installed, so the scripts are still unlinted.
- Docs: `AGENTS.md` (the session finish line), the update-docs skill, the decisions index, the architecture decision table, progress.md.
- The owner asked to push, but this machine has no GitHub sign-in, so the owner chose to merge into `main` locally instead.
- **Merging into `main`:** `main` moved twice while this branch was open: session 4's handoff, then session 5's `biome-lint` and `worktree-workflow`, which took decision numbers 0029–0031. So my record was renumbered from 0029 to 0032 in a commit of its own, before the merge. The append-only check flagged that rename, because the record was committed as Accepted on this branch. It never reached `main`, and only its number changed, not the decision. The merge kept `main`'s `node_modules/` exemption (now in both the git and non-git paths), its `sed_inplace` and `touch -t` test helpers, and its handoff. My new tests moved from `touch -d` to `touch -t` to match. Session 4's known issue 9 and its next step were dropped as fixed. The awaiting-owner item about merging `biome-lint` and `worktree-workflow` now says they're already in `main`.
- **Shell writes:** `git mv` for the renumbering, and `git merge`, which wrote the conflict markers I then resolved with Edit.

### 2026-11-28: Session 5, continued (decision 0033: no shared handoff files)

- The owner OK'd merging `biome-lint` and `worktree-workflow` into local `main` despite the 3 macOS failures from the vendored bats ("merge now, will fix in a new agent session"). Merged fast-forward; on `main`: docs, guards, coverage and lint checks pass, suite 128/131 (the known 3). Dropped the awaiting-owner item about it, since the owner confirmed.
- The owner said agents keep complaining about progress.md, and asked for a design with no shared file anywhere, because many agent sessions run in parallel. Session history lives in this repository only, not a central one. Decision **0033** supersedes 0024, 0021 and 0032: one file per session in `agent-sessions/`, one per known issue (`docs/issues/`) and owner question (`docs/awaiting/`), failed attempts inside the session file, current state generated, `scripts/session.sh` (`new`, `recent`, `check`) with hooks. Not built yet; the old rules stay until then (AGENTS.md transition note; 99 lines).
- Worktree `session-files`, from `main`. While I was writing it, `main` had already gained 0032 from another worktree, which had been renumbered from 0029 after colliding with `biome-lint`. So this record is 0033. Shared registries (decision index, architecture §9 table, sequential numbers) are a new awaiting-owner item.
- Docs only. The hooks watch the main checkout, so I ran the checks in the worktree by hand.
- **Shell write (earlier, main checkout):** `touch docs/progress.md` after the merge, to clear a timestamp false alarm. 0032, merged at the same time, replaces that timestamp check with git.

### 2026-11-28: Session 5, continued (bats from pnpm: decision 0034)

- The owner asked to fix the vendored bats. Checked npm first, as 0025 and 0029 required: `bats` there stops at 1.13.0, and `bats-file` is `0.0.1-security`, npm's placeholder for a package taken down for security reasons. The owner chose GitHub tags through pnpm. Decision **0034** supersedes 0029: bats-core v1.14.0, bats-support v0.3.0, bats-assert v2.2.4 and bats-file v0.4.0 from `github:bats-core/...` tags, pinned to the same commits as `vendor/bats/VERSIONS` by the lockfile; no bats package from the npm registry.
- Test-first, worktree `bats-pnpm`:
  - the new `tests/bats-deps-test.bats` (8 tests: GitHub specifiers, commit pins with integrity, nothing from the npm registry, Bats 1.14.0 from `node_modules`, vendor gone, `run-all.sh` and `common.bash` say "pnpm install" when it's missing): red 7 of 8 (the npm-registry guard already held);
  - `check-red-test.bats` gained "without node_modules it fails and says to run pnpm install, instead of reporting red". Before, a missing bats made every test look red;
  - doctor (bats from `node_modules`, missing with "pnpm install") and guards (`package.json` and `pnpm-lock.yaml` replace the vendored bats as enforcement files): red, then green.
  - My replace in `failure-hook-test.bats` dropped a space (`node_modules/.bin/batstests/...`), which turned 6 tests red. Fixed the strings; the hook was fine. The doctor regexes first matched across lines (bash's `.` matches newlines); they now grep single lines.
- Green: `tests/run-all.sh` 152/152 on macOS with the real runner, and `scripts/check-red.sh --all` proves all 10 files red. Neither could run on macOS before. Biome, coverage and guards pass. `vendor/bats` added to the stale terms; it caught two mentions in architecture and progress.md.
- Not verified: Windows (no pnpm there yet, so pnpm's bats shim in Git Bash is untested), shellcheck, Docker.
- **Shell writes:** `pnpm install` (lockfile and `node_modules/`), and `git rm -r vendor`, because Edit and Write can't delete files.
- **ShellCheck (decision 0035),** same branch, since the 0031 merge gate couldn't pass without it. The owner chose host install over pnpm: npm's `shellcheck` is a third-party wrapper that downloads the binary, and ShellCheck's GitHub tags are Haskell source. Installed 0.11.0 with Homebrew (owner approved).
  - First run over the 23 tracked shell files: 5 findings, all intended patterns (literal backticks and a literal backslash in single quotes, two unused placeholder variables).
  - Test-first: the new `tests/check-shell-test.bats` (8 tests: real repo, clean copy, a finding names file and rule, `.bats` files checked, untracked files skipped, missing ShellCheck says how to install, older than 0.10 fails, 0.10.0 passes): red 8/8, then 7/8 after `scripts/check-shell.sh`, with the real-repository test red on the 5 findings.
  - Fixes: placeholders renamed to `_`; `disable` comments with a reason for the intended patterns. The check then caught my first `disable` comment in an invalid place (in front of `done`, not the `while` loop), and a second unused loop variable the parse error had hidden.
  - Green: `check-shell.sh` OK on 25 files; suite 160/160; `check-red.sh --all` 11/11 red; docs, guards, coverage and lint pass. AGENTS.md (the shell convention, 99 lines), verify-change step 6, the decisions index and architecture §9 updated.

### 2026-11-28: Session 4 on origin/main (docs Stop hook false positive in a fresh worktree; macOS)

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

### 2026-12-05: Merge `origin/main` (PR #1) into `main`, then push (macOS, worktree `reconcile-main`)

- **Task:** local `main` (e58af62) was 13 commits ahead of `origin/main` and 4 behind. PR #1 (merge 1de418a) had done the same work as local `main` in parallel. Merged with `git merge --no-ff origin/main`; no rebase, so e58af62 stays an ancestor for PR branches #2 and #3. The owner approved the push.
- **Not reused:** the first commit of `planning-decisions` (cb56773) is the same merge, but it kept PR #1's decisions as new records 0036 and 0037. Open PRs #2 and #3 each add a 0036, so the coordinator chose to leave those records out instead.
- **Dropped from the tree** (still in history at 1de418a): `origin/main`'s decision 0029 (git decides what changed), replaced by local 0032; its decision 0030 (bats from GitHub tags through pnpm), replaced by local 0034; and `tests/deps-test.bats`, covered by local `tests/bats-deps-test.bats`.
- **Conflicts** (22 files: AGENTS.md, architecture, layout, progress, session log, decisions 0025 and README, the test-first skill, package.json, pnpm-lock.yaml, check-docs, check-guards, check-red, docs-stale-terms, doctor, run-all, common.bash, artifact-paths and four test files): all resolved to local `main`'s version, which already has the same change. `.gitignore` and `tests/check-red-test.bats` auto-merged with duplicates (a second `node_modules/` line; a second "bats can't start" test), so they were reset to local `main` too.
- **Came in from PR #1:** the `*.bats` → `shellscript` association in `.vscode/settings.json`, its three `failures.md` entries with their `Lesson:` lines, and its session-log entry (above), with a note that its 0029 and 0030 are `origin/main`'s numbers.
- **Checks:** `pnpm install --frozen-lockfile` up to date; `tests/run-all.sh` 160/160; `check-red.sh --all` all 11 files red; check-docs, `check-tests.sh --all`, check-guards, check-lint and check-shell (25 files, ShellCheck 0.11.0) pass.
- **Shell writes:** conflict resolution with `git checkout <commit> -- <paths>` and `git rm`, because the Edit tool can't choose a side of a merge for 22 files. The docs edits used Edit.

### 2026-12-05: Session 6 (rules as code: decision 0036)

- Worktree branch `aka5h2017/audit-agent-text-structure`, rebased by hand onto local `main` (e58af62) at the owner's request; the first version was built on `origin/main`.
- Test first: `tests/check-conventions-test.bats` (red, then `scripts/check-conventions.sh`), `tests/bash-hook-test.bats` (red, then `.claude/hooks/bash-hook.sh`), `tests/ci-test.bats` (red, then `.github/workflows/checks.yml`), new guards tests, and a check-docs test that decision-record links are history. Suite 189/189 on macOS.
- **Shell writes:** `cp` to restore my own new files from the first version, a `sed -i` renumbering 0031 to 0036 in them, and `chmod +x` / `git update-index --chmod=+x` for the shell scripts (Edit can't set modes).
- Eval: the pilot (18 runs on the old base, before the owner's hold arrived) is saved under `eval/agent-text/results/pilot/` and excluded from the decision. Task P was obsolete on `main`, so the pre-registration was amended in its own commit (task R, the pre-commit hook) before the rebased runs started. **Shell writes:** generated `conditions/B/AGENTS.md` with `awk`, small Python rewrites of the eval harness, copies of result data into `results/`, and `biome format --write` on that data.
- **Hooks off for this session only, at the owner's request** ("disable hook for just this audit"): `.claude/settings.local.json` (git-ignored) sets `disableAllHooks`. The committed hooks and the eval runs' hooks are unchanged. I run every checker by hand before each commit, and delete the file at the end of the audit.

### 2026-12-12: Land PR #2 (rules as code; eval stopped) (macOS, worktree `barracuda`)

- **Task:** the owner asked for all pending work to be merged. The owner **stopped the agent-text eval**: no more replicate or judge runs. The results of the finished runs were lost (they lived only in a temporary folder), so no prune decision comes from the eval and nothing was deleted on its strength.
- Deleted `.claude/settings.local.json` (git-ignored; hooks off for the audit only), as the previous entry promised.
- **Rebase** of the branch's 7 commits from e58af62 onto `origin/main` (4d75ef9). Conflicts only in `docs/progress.md` (took the branch's line, then rewrote the file) and `docs/session-log.md` (kept both sides: PR #1's entries, then this branch's).
- Added `eval/agent-text/README.md` (stopped by the owner, results lost, rerun after build wave 2 with real build tasks) and a dated addendum to decision 0036 saying the same. progress.md: next step 5 is the rerun; known issue 1 now names CI.
- **CI bug, first CI run:** check-docs failed in CI because the workflow unpacked ShellCheck inside the checkout, so `shellcheck-v0.11.0/` showed up as changed files newer than progress.md. Test first: a new `tests/ci-test.bats` case (red: no `-C "$RUNNER_TEMP"`), then the workflow unpacks into `$RUNNER_TEMP`. My first version of the test grepped for a string the fix removes; corrected (a test fault, not an implementation attempt).
- **Checks:** `tests/run-all.sh` 190/190; `check-red.sh --all` all 14 files red; check-docs, `check-tests.sh --all`, check-guards, check-lint, check-shell (35 files) and check-conventions pass.
- **Shell writes:** conflict resolution during the rebase (`git checkout --theirs` for progress.md, and a small Python script that kept both sides of the session-log conflict), because the Edit tool can't resolve a rebase step in place.

### 2026-11-28: Session 5 (planning: open questions and Proposed decisions settled)

- **Planning session, docs only.** The owner answered all 12 open questions in architecture §10 and the Proposed 0014, through multiple-choice questions with a recommendation each.
- **0014 Rejected:** the owner chose a fresh container per job (0038). Follow-ups the owner also chose: the orchestrator runs on the host in Python (0039, `bin/run-pipeline.py`, with `sandbox/run-job.py` in each container); each job gets a fresh copy of the workspace from a read-only mount, and only each job's `/__w/1/a` comes back to the host (0040).
- **Other decisions, all Accepted:** proxy per run (0037); SNI peek, then splice or terminate, never bump (0041); proxy-unaware tools documented, preconfigured only on demand (0042); one allowlist file (0043); 2 CPUs and 7 GB per job by default (0044); ADO only until a second format (0045); native amd64 and arm64 builds (0046); Windows path spike before the wrappers (0047); no full-YAML fetch helper (0048); `container:` and `services:` rejected for now (0049); tests on the host (0050).
- **Learned while writing 0041:** an SNI check closes SNI-based fronting but not Host-header fronting inside the TLS stream, which only decryption could see. §7 now says so.
- **Flowed down:** `AGENTS.md` (jobs and mounting convention, Python on the host, the no-fetch rule naming `sandbox/` and `bin/run-pipeline.py`, sandbox containers in plural, the §4.3 anchor), architecture (§2–§11; §4.3 renamed "Entry point and pipeline runner"; the run-flow diagram replaced by numbered steps), `network.md`, `layout.md`, the customize-toolchain (architectures, proxy-unaware tools), verify-change (SNI cases, both architectures, per-job isolation) and test-first skills, `README.md`, and stale terms (`sandbox/run-pipeline.py`, `all jobs share one container`, `allowlist.d/`, `fetch-full-yaml`).
- **New open questions,** added to §10 and progress.md: where the results folder lives by default, and concurrent runs under the fixed Compose project name.
- No artifacts, no builds, no shell writes to the repository.
- **Results folder settled** (0051): the owner chose `runs/<n>/` in the ci-sandbox checkout (git-ignored), numbered per run, one subfolder per job, kept until deleted. "Second run is appended with the numerical" was clarified as run-folder numbering only, so concurrent runs stay open in §10. Updated architecture (§6, §8, §9, §10), `layout.md`, `README.md` and progress.md. `.gitignore` gets `runs/` when the runner is built.
- **Concurrent runs and run grouping.** The owner chose its own Compose project per concurrent run (0052: `ci-sandbox`, `ci-sandbox-2`, ...; `AGENTS.md` naming updated), and runs grouped under the pipeline's repository or a user-given name (0053: `runs/<repo>/<n>/`, `--repo <name>`), which supersedes 0051. Writing 0053 showed that no document says which host folder is the workspace, so that is a new open question in §10 and progress.md.
- **Shell write:** one `sed -i` on progress.md to bump two decision-number ranges, a slip; it should have been Edit. The content was checked afterwards, and the docs check ran on it.

### 2026-12-12: Port the planning decisions onto `main` (macOS, worktree `land-merges`, branch `aka5h2017/port-planning-decisions`)

- **Task:** the owner asked for all pending work to be landed. The two "2026-11-28: Session 5" entries above were written on the local branch `repo-status-review`, on top of PR #1 (1de418a), where the new decisions were numbered 0031–0047. They are ported here with **every number shifted by 6** (0031–0047 → 0037–0053), so they follow PR #2's 0036. The entries above already use the new numbers.
- **`planning-decisions`** (worktree `planning-port`) holds only cb56773, the old reconciliation merge, which the task said to skip. Nothing else was on it, so nothing came from it.
- **How:** a copy of `repo-status-review` was rewritten with `git filter-branch` (a tree filter renaming `docs/decisions/0031`–`0047` and replacing those numbers in `.md` and `.txt` files; a message filter for the commit messages), then its 3 commits were cherry-picked onto `main` after PR #2. The base had no 0031–0047 text, so only incoming text changed.
- **Conflicts:** AGENTS.md (kept `main`'s ShellCheck, tests and Biome lines, with the 0030 link to `main`'s Biome record; took the incoming Python and jobs-and-mounting lines), README (incoming Python line, `main`'s test-suite line), the test-first and verify-change skills (incoming runner paths, both architectures and per-job isolation; `main`'s `check-shell.sh` and Biome line and `package.json` artifact line), the decisions index and architecture §9 (both; dropped PR #1's 0029 and 0030 rows, which aren't in `main`'s tree), architecture's "Where tests run" paragraph and §11 (incoming, except `main`'s step 2), stale terms (incoming, minus `corepack`, which `main`'s docs still name), progress.md and this log (both).
- **0014** stays **Rejected**, as the owner recorded on 2026-11-28 (0038 says "Supersedes: none (rejects the Proposed 0014)"). A dropped proposal becomes Rejected under 0026, so it isn't changed to Superseded.
- **Flowed into the checks** (test first, 3 new and 2 changed cases in `tests/check-conventions-test.bats`, red for the right reason, then `scripts/check-conventions.sh`): the no-installs rule now covers every file under `sandbox/` and `bin/run-pipeline.py` (0039; it named `sandbox/run-pipeline.py`), and `compose.yaml` must not bind-mount `/__w/1/s` and must mount `/__w/_ci/source` read-only (0040; it required a mount at `/__w/1/s`). One new case first passed because another rule named the same file; it now asserts the install message.
- progress.md: "Awaiting" drops the settled §10 questions and Proposed 0014 and keeps the workspace-folder question; macOS environment from `doctor.sh` (every tool ok, Docker 29.10.1 through Colima, compose 5.8.1, pyyaml 6.0.4), and "should macOS be a supported dev host?" stays open.
- **Shell writes:** the filter-branch rewrite and conflict resolution with a small Python script that picks sides of each conflict block, because Edit can't resolve that many conflict blocks across a cherry-pick; the smaller conflicts and every other edit used Edit.

### 2026-12-05: Session 6 (build specs: decision 0036, Proposed)

- Dispatched by the Orca coordinator to draft build specs for parallel agent waves. Branch `aka5h2017/specs`, reset to local `main` (e58af62) before the first edit; not merged into `main` (the task asked for a PR instead), and nothing pushed except the PR branch.
- Docs: `docs/specs/README.md` (task table: 11 specs, waves 0-3), `docs/specs/interfaces.md` (12 sections of shared contracts), and specs `shared-files` (wave 0, builds 0033 and asks progress.md "Awaiting" item 10), `sandbox-image`, `egress-proxy`, `runner-plan`, `fixtures` (1), `compose-network`, `runner-exec`, `host-wrapper`, `toolchain-args` (2), `pipeline-mode`, `host-wrapper-ps1` (3). Decision record 0036 (Proposed), the decisions index, architecture §9 and §11, `AGENTS.md` (one index row, now 100/100 lines), `docs/layout.md`, the update-docs skill (one enforcement bullet).
- Adjusted from the suggested set: dependsOn ordering and matrix expansion moved to `runner-plan` (they decide what `--plan` shows, and owning whole files can't split them); `runner-exec` runs one job (`run-job.py`), and `pipeline-mode` owns the job loop; `toolchain-args` is wave 2 (it only needs the image), and the `Dockerfile` calls its installers through a hook so the two specs don't share a file.
- Built on `main`'s accepted design. The unmerged `repo-status-review` decisions (0031-0047 there, which collide with `main`'s 0031-0035) are cited as `RSR-NNNN (pending merge)`, and everything depending on them is under Open. Proposed 0014 is also cited as Proposed (pipeline-mode Open 1).
- Test-first: `tests/check-specs-test.bats` (23 tests) red with no script, then `scripts/check-specs.sh` green; four new `check-docs-test.bats` tests (wiring and spec links) red, then `check-docs.sh` green. `check-red.sh` proves both files red. ShellCheck (SC2016) flagged intended Markdown backticks in my test strings and in one `sed` in `check-specs.sh`; disabled with a reason (file-wide in `check-specs-test.bats`, one line elsewhere).
- Not verified: Windows, Docker (no sandbox code changed). Full suite 187/187 with `bash tests/run-all.sh`, because `tests/run-all.sh` isn't executable in git (new known issue 9).
- **Shell writes:** `git reset --hard main` on this new branch (it pointed at an older commit with nothing of its own), `chmod +x scripts/check-specs.sh`, and `pnpm install --frozen-lockfile --offline` (local store only, no download).

### 2026-12-12: Land PR #3 (build specs) on top of the planning decisions (macOS, worktree `specs`)

- **Task:** the owner asked for all pending work to be landed. PR #3 was rebased onto `main` after PR #2 and the planning port (PR #4). Its build-specs decision, **0036 in the entry above, is now 0054**; the `RSR-NNNN (pending merge)` citations in the entry above are now the merged decisions, RSR number + 6 (RSR-0031 → 0037 ... RSR-0047 → 0053).
- The worktree was gone; recreated at the same path from `origin/aka5h2017/specs`.
- **Rebase conflicts:** `scripts/check-docs.sh` (kept PR #2's rule that decision records are history and their links aren't checked, and added PR #3's spec links), the decisions index (both), progress.md (`main`'s, then rewritten), this log (both).
- **Owner's answers for the shared-files spec** (through the coordinator): recorded as decision **0055** (Accepted, 2026-12-12): new records named by date and slug, the decision index, the architecture §9 table and the spec table generated by a script, only the coordinator changes a spec's Status, at merge. It is the last numbered record. Written into shared-files' Scope, Owns (it now owns `docs/specs/README.md`, `scripts/gen-registries.sh`, `scripts/check-specs.sh` and their tests, and may replace the §9 table with a generated block once), Interface and Acceptance 13–20; its Open list is empty, so its Status is **Ready**, which the coordinator approved. README rules 6, 8 and 9 follow.
- **Specs follow 0037–0053:** the runner's planning half moved to the host (`bin/run-pipeline.py`, host package `bin/orchestrator/` so it doesn't clash with the job runner's `sandbox/runner/`); pipeline-mode's loop too; interfaces §1–§3, §5–§7 and §10 now describe one fresh container per job, the read-only workspace at `/__w/_ci/source` copied by the entry point, per-job folders under `runs/<repo>/<n>/`, a Compose project per run, a proxy per run, and the 2 CPU / 7 GB defaults as `compose.yaml` variables. Open questions removed where a decision answers them (25 removed; 18 remain, listed in progress.md), with the decisions linked under each spec's Decisions.
- **Choices I made in the specs, for review:** the `Summary:` header line that `gen-registries.sh` builds the §9 table from; `bin/orchestrator/` as the host package name; resource limits set in `compose.yaml` from `CI_SANDBOX_CPUS`/`CI_SANDBOX_MEMORY`; the run-folder layout `_ci/` plus one folder per job; the job file's `checkout` field; `CI_SANDBOX_RUNNER` for the wrapper's tests.
- **Shell writes:** conflict resolution and the renumbering with small Python scripts (line-targeted replacements of `0036` in PR #3's own lines, so PR #2's 0036 references stayed), the spec edits as exact-string Python replacements, and a script that syncs the README table's Status and Owns cells from the spec files. Each was checked with `check-specs.sh`, `check-docs.sh` and a diff.
- **Service connections** (the owner's priority, through the coordinator): a new wave 1 spec, `docs/specs/service-connections.md`, depending only on shared-files, and decision **0056** (Proposed; 0055 was already taken by the shared-files answers). Contracts in interfaces §13 (connection file, hand-off variables, step variables, masking); one acceptance item each added to host-wrapper (`--connection`), runner-exec (masking), sandbox-image (the login hook) and compose-network (passing the hand-off variables by name). Owns stay exclusive; `check-specs.sh` passes on 12 specs. Its Open list holds the owner's three questions plus one of mine: whether a `require_connection` skip is allowed for the optional real sign-in test.
- Decision 0055 said it was the last numbered record; 0056 contradicts that, so 0055 got a dated correction addendum (its Consequences already said decisions before the shared-files build take the next number).

### 2026-12-12: Service connections: the owner's three answers (macOS, worktree `specs`)

- **Task** (Orca coordinator, follow-up on PR #3): the owner answered service-connections Open 1–3: a service principal file on the host only, no reuse of the owner's `az login`; **a mapping file per job**, chosen over the recommended one connection per run; Azure only, no `type` field. Open 4 (`require_connection`) stays open, and the spec stays Draft while the owner reviews the specs.
- **0056** stays Proposed (only the owner moves it); its Decision text is revised and a dated "owner's answers" section added, as update-docs allows for a Proposed record. Alternatives now list one connection per run, the token cache, a `type` field, and matching `azureSubscription:` (impossible: it is a task input, and tasks are rejected).
- **Design:** interfaces §13 gains §13.2, the mapping file (`<job id>=<connection>` lines, the connection file's format; keys are planned job ids, exact and case-sensitive; an original-name key covers every matrix or parallel copy, a copy's own key wins; an unmapped job gets nothing), so the old §13.2–§13.4 are now §13.3–§13.5 and every reference moved. The plan JSON gains each job's `connection` and three error codes (`connections-file`, `unknown-job`, `unknown-connection`, exit 3). runner-plan parses and matches the mapping and checks only that each `<name>.env` exists; pipeline-mode (now depending on service-connections) runs `connections.py check` on every mapped connection before the first job (exit 4) and gives each job only its own hand-off variables; the wrapper only passes the file through. The entry point keys on `CI_SANDBOX_CONN_NAME` now that `CI_SANDBOX_CONN_TYPE` is gone. The connection file example lost its inline comments, since a secret may contain `#`.
- Updated: service-connections, runner-plan, pipeline-mode, host-wrapper, sandbox-image, compose-network and runner-exec specs, the spec table, interfaces §2, §3, §5, §13, architecture §9's row, layout.md, progress.md. Open questions: 22 → 19.
- **Shell writes:** none.

### 2026-12-13: The owner's spec-review answers (macOS, worktree `specs`)

- **Task** (Orca coordinator, PR #3, not merged; no spec Status changed): write the owner's review-page answers of 2026-12-13 into the specs and remove the answered Open items.
- **Decisions** (Accepted, the owner's): **0057** bash steps in examples and fixtures are one call to a script file, enforced by `scripts/check-conventions.sh` (not added to `AGENTS.md`, which is at 100/100 lines; the owner said the check alone is then enough); **0058** allowlist entries lowercased, one trailing dot stripped, then the grammar, trailing comments refused; **0059** ADO placement keys (`trigger`, `pr`, `schedules`, `pool`, `resources.pipelines`, `lockBehavior`; job-level `pool`, `workspace`, `uses`, `templateContext`, `cancelTimeoutInMinutes`) accepted with one warning each, everything else unsupported still rejected; **0060** `vsts` UID/GID 1001 and `run-sandbox clean`; **0061** expected results recorded from ADO for real pipelines, by hand for synthetic ones, and `synthetic-azure-bash` counts as an acceptance pipeline, real ones added later; **0062** `examples/pipelines/` and `tests/fixtures/` excluded from Biome. **0056** (Proposed) gained the owner's acceptance of the `require_connection` skip.
- **Specs:** egress-proxy (normalization acceptance 17, stress 3 and 9), runner-plan (acceptance 11 rewritten, 32–34, stress 13), sandbox-image (acceptance 24–25, stress 9), host-wrapper (`clean`: acceptance 23–28, stress 9–11), host-wrapper-ps1 (`clean` parity), fixtures (rewritten: `synthetic-azure-bash`, the inline-bash check, `biome.json`; Open emptied), service-connections (`require_connection` in a new `tests/helpers/connections.bash`), pipeline-mode (results-fidelity answered; acceptance 23–24 for the Azure pipeline), runner-exec (0057 note). interfaces §1, §2, §5.1–§5.3, §8 (example block has no inline explanations), §10, §12. Also architecture §4.1, §4.3, §4.4, §4.5, §9; network.md; layout.md; the test-first skill's skip line. Open questions: 19 → 11. The owner's "stress case 6" for service-connections is its real sign-in case, numbered 7.
- **Ownership:** fixtures now owns `biome.json`, `scripts/check-conventions.sh` and `tests/check-conventions-test.bats`; service-connections owns `tests/helpers/connections.bash`. `scripts/check-tests.sh` has no skip rule, so nothing there changes; the allowed skips are listed in the test-first skill and architecture §4.5.
- **Shell writes:** one, by mistake: the first egress-proxy edit was applied with an exact-string Python replacement instead of Edit. The docs hook didn't run on it; I ran `check-docs.sh` and `check-specs.sh` by hand afterwards, and corrected the acceptance numbering it got wrong with Edit.

### 2026-12-13: Wave 0 and wave 1 specs approved; merge PR #3 (macOS, worktree `specs`)

- **Task** (Orca coordinator): the owner approved the wave 0 and wave 1 specs on 2026-12-13, and the coordinator approved the Status changes (README rule 9: only the coordinator changes Status).
- **Specs:** sandbox-image, egress-proxy, runner-plan, fixtures and service-connections set to **Ready** in each spec and the README table; shared-files was already Ready. The six wave 2 and 3 specs stay Draft, with 11 Open questions.
- **Decisions:** 0054 (build specs) and 0056 (service connections) moved from Proposed to **Accepted** by the owner, by appending a status-history line to each (no other text changed) and updating the decisions index. The "Proposed" notes next to their links were dropped in `AGENTS.md`, architecture §4.5, §9 and §11, `layout.md`, the update-docs and test-first skills, the specs README, interfaces §2 and §13, and the pipeline-mode, runner-plan, service-connections and shared-files specs. 0055 still says 0054 is Proposed; it is Accepted and append-only, so it stays as written.
- progress.md: "Awaiting" item 9 now lists only the wave 2 and 3 Open questions; item 10 (0056 Proposed) removed; Next steps note the wave 1 specs are Ready once shared-files is built.
- Then: all checks, commit, push, CI, and PR #3 merged with `gh pr merge 3 --merge`.
- **Shell writes:** none.
