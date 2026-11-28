# Progress

**Last updated:** 2026-11-27

The handoff note between agent sessions. **Read this first** when you start a session, after `AGENTS.md`. **Update it last** before you end one.

How to keep it:

- **Current state**, **Known issues** and **Next steps** describe the present. Rewrite them so they are always true. Remove items once they're done.
- **Session log** is history. Add a new entry at the bottom for each session, and never edit old entries.
- Keep it short. Put rules in `AGENTS.md`, design in `docs/architecture.md`, and reasoning in `docs/decisions/`. This file only says where things stand and links to them.

## Current state

**Phase:** Planning. Docs only. **No code has been written yet.**

| Area | State |
| --- | --- |
| `AGENTS.md` | Written, 321 / 500 lines. In sync with `docs/architecture.md` and decisions 0001–0014 |
| `docs/architecture.md` | Draft. Up to date with all decisions so far |
| `docs/decisions/` | Records 0001–0022. 0014 is Proposed; 0017, 0018 and 0020 are superseded (by 0018, 0019 and 0021); the rest are Accepted |
| `.claude/skills/update-docs/SKILL.md` | Written. Defines the docs flow, the 500-line limit and the decision-record steps |
| `.claude/skills/test-first/SKILL.md` | Written. Every artifact needs a failing test first (decision 0016) |
| `CLAUDE.md` | Imports `AGENTS.md` and this file, so Claude Code always loads them |
| `scripts/check-docs.sh` + `.claude/settings.json` hooks | Enforce the docs rules after every `.md` edit and before each turn ends. Tested: every check catches its violation |
| `scripts/check-tests.sh` + hooks | Block writing any artifact (`tests/artifact-paths.txt`) that no test covers. Written test-first: `tests/check-tests-test.sh`, 25/25 passing. This test is plain Bash. Under decision 0019 all tests are bats-core (`<name>-test.bats`), so it gets ported once bats is vendored |
| `docs/failures.md` + `scripts/hooks/failure-hook.sh` | Records failed implementation attempts (decision 0021): automatically when a test run fails after a covered artifact changed, and by hand with `note`. SessionStart shows the latest 15. Test-first: `tests/failure-hook-test.sh` 30/30, `tests/check-tests-test.sh` 27/27. Seen live ignoring a non-test failure. The file still holds 2 entries from the broader 0020 scope, above a marker line |
| `scripts/hooks/context-hook.sh` (Stop) | Shows the estimated context window used and left after each turn (decision 0022). Test-first: `tests/context-hook-test.sh` 25/25. Checked on this session's real transcript |
| `.gitattributes` | Forces LF line endings |
| `.vscode/settings.json` | Opens `.md` files in preview |
| Dockerfile, proxy, Compose, `sandbox/`, `bin/`, examples, README | Not started. The hooks will block each one until a test covers it |
| Git | **Not a git repository yet** |

## Known issues

1. **The local folder is still named `ado-sandbox`.** The project is named ci-sandbox ([0010](decisions/0010-project-name-ci-sandbox.md)). The repository owner will rename the folder; agents shouldn't do it from inside a session.
2. **No git repository.** The append-only check for decision records in `scripts/check-docs.sh` is skipped until the repository has a first commit. Ask the repository owner before initializing it.
3. **The checks only run automatically in Claude Code.** Other agents and humans must run `bash scripts/check-docs.sh` and `bash scripts/check-tests.sh --all` themselves, until they are also pre-commit hooks or CI steps.
4. **Test presence is enforced; red-first is not.** The hooks check that a covering test exists, not that it was seen failing before the artifact was written. That still relies on the test-first skill and the session log.
5. **The docs tooling isn't covered by tests.** `scripts/check-docs.sh` and `scripts/hooks/docs-hook.sh` were tested by hand, not test-first, so they aren't listed in `tests/artifact-paths.txt`. Add a `tests/check-docs-test.bats` and list them there.
6. **Tests are in transition to bats-core.** The docs say every test is `<name>-test.bats` (decision 0019), but bats isn't vendored yet. `tests/check-tests-test.sh`, `tests/failure-hook-test.sh` and `tests/context-hook-test.sh` are still plain Bash, and the checker still accepts them until next step 4 is done.
7. **The failure rule depends on modification times.** If a test is edited after a failed attempt, the next failure looks like a red run and isn't recorded. Piped test runs (`| grep`) hide the exit code from the hook. Manual `note` entries cover the gaps (0021).
8. **The context window size is an assumption** (decision 0022): 1M for Claude 5 and `[1m]` models, 200k otherwise. Set `CI_SANDBOX_CONTEXT_WINDOW` if it's wrong.
9. **shellcheck isn't installed,** so the scripts haven't been linted, although `AGENTS.md` requires it.

## Next steps

In order:

1. Get answers from the repository owner on the open questions in `docs/architecture.md` §10 that block building. The most important are proxy lifetime (1), a fresh container per job (10, which decides [0014](decisions/0014-one-container-per-run.md)), and Windows path handling (8). Record each answer as a decision record.
2. `git init` and a first commit, once the repository owner agrees. Then consider adding `scripts/check-docs.sh` as a pre-commit hook.
3. Collect 2–3 real fully built pipelines into `examples/pipelines/`, with secrets removed and `task:` steps rewritten as bash. This is the first step in the build order (`docs/architecture.md` §11).
4. Set up the test harness (`docs/architecture.md` §11 step 2), test-first:
   1. vendor bats-core, bats-support, bats-assert and bats-file into `vendor/bats/` at pinned tags;
   2. write `tests/helpers/common.bash` and `tests/run-all.sh`;
   3. port `tests/check-tests-test.sh`, `tests/failure-hook-test.sh` and `tests/context-hook-test.sh` to `.bats`;
   4. restrict `scripts/check-tests.sh` to `*-test.bats`, and delete `tests/lib/` and the old test.
5. Start building, following the build order in `docs/architecture.md` §11, **test first**: for each step, write the tests, see them fail, then build the artifact (test-first skill).

## Session log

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
