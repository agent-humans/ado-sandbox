---
name: test-first
description: Test-first workflow for ci-sandbox. Use before writing or changing ANY artifact that delivers behavior — Dockerfile, compose.yaml, proxy config, allowlist handling, sandbox/ scripts, run-pipeline.py, bin/ wrappers — and before fixing any bug. Write the failing test for the requirement first, see it fail, then write the artifact that makes it pass.
---

# Test first in ci-sandbox

## The rule

**No artifact without a failing test first.** For every requirement, the order is always:

```text
requirement ──▶ test ──▶ RED (fails, for the right reason) ──▶ artifact ──▶ GREEN ──▶ whole suite green
```

This is decision [0016](../../../docs/decisions/0016-test-first.md). An artifact is anything that delivers behavior:

- `Dockerfile`, `proxy/Dockerfile`, `compose.yaml`
- `proxy/squid.conf` and allowlist handling
- `sandbox/` scripts and `run-pipeline.py`
- `bin/run-sandbox` and `bin/run-sandbox.ps1`

Docs-only changes need no new test; `scripts/check-docs.sh` covers them.

## Procedure

### 1. Pin down the requirement

- Find where the requirement is written: an `AGENTS.md` hard requirement, a section of `docs/architecture.md`, or a decision record in `docs/decisions/`.
- If it isn't written down anywhere, stop. A new requirement goes into the docs first (follow the update-docs skill), and only then gets a test.
- Restate it as one observable outcome. For example: "a `task:` step makes `run-sandbox pipeline` exit non-zero before any step runs, and the output names the step."

### 2. Write the test

**Write tests in bats-core, in files named `<name>-test.bats`** ([0019](../../../docs/decisions/0019-bats-core-for-tests.md); conventions in [docs/architecture.md §4.5](../../../docs/architecture.md#45-test-suite-tests-bats-core)). No other names count as tests.

- Name each test as a requirement sentence: `@test "a task step is rejected before any step runs"`.
- Load `tests/helpers/common.bash` in `setup`, and use bats-assert (`assert_success`, `assert_failure`, `assert_output --partial ...`).
- Tag tests that need Docker with `# bats test_tags=docker`, and call `require_docker`.
- Run everything with `tests/run-all.sh`. Run one file with `tests/run-all.sh` plus bats options, or with the bats binary directly: `node_modules/.bin/bats tests/<name>-test.bats` once bats is installed with pnpm ([0025](../../../docs/decisions/0025-install-bats-with-pnpm.md)), or `vendor/bats/bats-core/bin/bats tests/<name>-test.bats` until then.

Put it where the requirement belongs:

| Requirement area | Test location |
| --- | --- |
| Network boundary, proxy, allowlist | `tests/network-test.bats` |
| User, sudo, capabilities | `tests/sudo-test.bats` |
| Pipeline behavior, end to end | `tests/pipeline-test.bats`, with inputs and expected results in `tests/fixtures/pipelines/` |
| Runner internals (validation, planning, conditions, variables) | `tests/runner-test.bats`, calling `run-pipeline.py --plan` on fixtures |
| Image contents, build args | A shell test that builds or inspects the image |

Rules for the test:

- **Declare coverage** with a `# Covers: <glob> [<glob>...]` line in the test file, for example `# Covers: sandbox/run-pipeline.py`. The test file must be named `<name>-test.bats`, under `tests/` and outside `tests/fixtures/`. **This is enforced:** the PreToolUse hook blocks any Edit or Write to a path in `tests/artifact-paths.txt` until a test covers it, and the Stop hook scans the whole repo. Check it yourself with `bash scripts/check-tests.sh <path>`.
- **Cite the source** in a comment next to the test, for example `# Requirement: AGENTS.md hard requirement 6 (bash steps only); decision 0012`.
- **Test the outcome, not the implementation.** Check exit codes, output, files and network results, the way a user or pipeline would see them.
- **One requirement per test case,** with a name that says what must be true: `test_task_step_rejected_before_run`.
- **Include the negative case.** Check that forbidden things fail: unlisted hosts, IP literals, `task:` steps, `--noproxy` bypass.
- Use the bats-assert and bats-file assertions, and the helpers in `tests/helpers/common.bash`. Add new helpers there, test-first, when a pattern repeats.

### 3. Run it: RED

- Run the test before writing any artifact. It must **fail**.
- Check that it fails **for the reason you expect**. "Command not found" or a syntax error in the test is not a real red.
- If it passes already, stop and investigate. Either the requirement is already met (so say so, and keep the test), or the test is wrong (so fix the test until it can fail).
- Keep the key line of the failure output for your report.

### 4. Write the artifact

- Write the **smallest** change that makes the test pass. Don't build features no test asks for. They'd be untested.
- Follow `AGENTS.md`: conventions, hard requirements, things not to do.

### 5. Run it: GREEN

- Run the new test and see it pass.
- **Prove it can fail:** `bash scripts/check-red.sh tests/<name>-test.bats`. It deletes the covered artifacts in a throwaway copy and requires the test to fail (decision 0023). A test that still passes is vacuous: fix the test, not the check. This matters most when a test is added for an artifact that already exists, because then there was no natural red run.
- Run the **whole suite** (`tests/run-all.sh`) to catch regressions, and run `bash scripts/check-docs.sh` and `bash scripts/check-guards.sh`.
- Clean up with the tests green. Tidy the artifact and the test, then run everything again.

### 5a. When the artifact won't go green

- A test run that fails after you changed a covered artifact is a **failed implementation attempt**. The PostToolUseFailure hook records it in `docs/failures.md` (decision 0021), so run tests directly, not piped into `grep` or `tail`.
- If you abandon an approach, revert an attempt, or conclude a requirement can't be met as written, record it by hand: `bash scripts/hooks/failure-hook.sh note "<requirement or test>" "<what was tried and why it failed>"`. If it taught something, add a `- Lesson:` line.
- Expected red runs (step 3) are not failures, and aren't recorded.

### 6. Record and report

- In `docs/progress.md`, update the current state, and add a session log line for each requirement: the test name, a one-line summary of the red, and green.
- Tell the user, for each requirement: its source, the test, how it failed first, and that it now passes. If a test couldn't run, say so and why.

## Never

- **Never write or change an artifact before its test exists and has been seen failing.**
- **Never get around the coverage check.** Don't remove paths from `tests/artifact-paths.txt`, add `Covers:` lines to tests that don't really test the artifact, or write artifacts through shell commands to avoid the hook.
- **Never weaken, skip, comment out or delete a test** to make an artifact pass. If a test looks wrong, the requirement has to change first, recorded as `AGENTS.md` → decision record → docs. Then change the test, see the new version fail, and only then change the artifact.
- **Never change a test and its artifact in the same step.** Change one, run, then the other.
- **Never claim green without running the tests.** If Docker or another dependency isn't available, write the test, explain that it couldn't be run, and report the change as unverified.
- **Never add allowlist entries to make a test pass** (from `AGENTS.md`).

## Bugs

A bug fix follows the same path. First write a test that reproduces the bug, and see it fail. Then fix the artifact and see it pass. The test stays, so the bug can't come back.
