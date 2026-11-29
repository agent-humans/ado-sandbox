# 0021. `docs/failures.md` records failed implementation attempts only

- **Date:** 2026-11-27
- **Area:** dev-experience
- **Deciders:** Repository owner
- **Supersedes:** [0020](0020-record-every-failure.md)

## Context

[0020](0020-record-every-failure.md) recorded every failure: every failed command, edit, blocked action and API error. The repository owner clarified that the log is meant for **failures to implement something**: attempts to meet a requirement that didn't work. A failed `ls` or an expected red test run is noise that buries those.

## Decision

`docs/failures.md` records **failed implementation attempts**. It stays append-only, with one line per entry and optional indented `- Lesson:` lines.

**Recorded automatically.** `scripts/hooks/failure-hook.sh record` runs on PostToolUseFailure. It writes a line only when a command that runs a test file fails, **and** at least one artifact the test covers (through its `# Covers:` line) has changed since the test was last changed. That is a failed attempt to turn the test green. The test files are `tests/**/*-test.bats`, plus the transitional `*-test.sh`. The line names the test, the changed artifacts and the first failure line:

`- <UTC time> · implementation · <test> → <artifacts> · <first failing line>`

**Not recorded:**

- **The red step of test-first:** the test is newer than every artifact it covers, or none of them exist yet. That failure is expected.
- Any other failed command or edit.
- Blocks by `docs-hook.sh` or `tests-hook.sh`; those are process checks.
- API errors (`StopFailure`).

**Recorded by hand.** When an agent abandons an approach, reverts an attempt, or can't meet a requirement, it records why:

`bash scripts/hooks/failure-hook.sh note "<requirement or test>" "<what was tried and why it failed>"`

The SessionStart hook still shows the latest entries to every new session.

Entries written under 0020's broader scope stay in the file, because it's append-only. A marker line notes where the new scope begins.

## Consequences

- The log holds the signal: what was tried for which requirement, and how it failed.
- The automatic rule depends on file modification times. If a test is edited after a failed attempt, the next failure is treated as a red run and isn't recorded. Manual entries cover what the rule misses.
- A test run whose exit code is hidden, for example piped into `grep` or `tail`, doesn't trigger the hook. Run tests directly, or through `tests/run-all.sh`.

## Alternatives considered

- **Every failure (0020).** Rejected by the repository owner: too much noise.
- **Manual entries only.** Rejected: agents forget. The modification-time rule catches the most common case, a failing green attempt, without asking the agent to remember.
- **Recording every red test run.** Rejected: red is the expected first step of test-first, not a failure.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-11-27: Accepted
- 2026-11-28: Superseded by [0033](0033-one-file-per-session-no-shared-files.md)
