# 0017. Enforce test presence with a check script and Claude Code hooks

- **Date:** 2026-11-27
- **Area:** testing
- **Deciders:** Repository owner
- **Supersedes:** none

## Context

[0016](0016-test-first.md) requires a failing test before every artifact. When it was written, it relied on the test-first skill and review, so an agent could write an artifact with no test at all and nothing would stop it. Docs rules are already enforced mechanically ([0015](0015-enforce-docs-rules-with-checks.md)). Test first should be too, wherever a script can check it.

## Decision

- `tests/artifact-paths.txt` lists the paths that are artifacts (globs): `Dockerfile`, `compose.yaml`, `proxy/*`, `sandbox/*`, `bin/*`, and the enforcement scripts themselves.
- A test declares coverage with a `# Covers: <glob> [<glob>...]` line, in a file named `test_*` under `tests/` and outside `tests/fixtures/`.
- `scripts/check-tests.sh <path>...` refuses any artifact path that no test covers. `--all` checks every artifact in the repository. It accepts relative, absolute and Windows paths.
- `.claude/settings.json` runs it through `scripts/hooks/tests-hook.sh`:
  - **PreToolUse** on `Edit|Write`: an uncovered artifact can't be written at all. The block, with instructions, goes back to the agent.
  - **Stop**: scans every artifact, which catches files written by other means, such as shell commands. It doesn't block twice in a row.
- Removing a path from `tests/artifact-paths.txt`, or a `Covers:` line from a test, counts as weakening a test.

The scripts were built test-first: `tests/test_check_tests.sh` was written and seen failing before they existed.

## Consequences

- An artifact can't come into being in a Claude Code session without a test that claims to cover it.
- The check proves a covering test **exists**. It doesn't prove the test was seen failing first, or that it really tests the artifact. That part of 0016 still relies on the skill, the session log and review. Recording test runs to enforce red-first is possible later.
- Other agents and humans must run `scripts/check-tests.sh --all` themselves, until it also runs as a pre-commit hook or in CI.
- The docs tooling (`scripts/check-docs.sh`, `scripts/hooks/docs-hook.sh`) predates this decision and isn't listed as an artifact yet. Adding it needs a test first.

## Alternatives considered

- **Mapping artifacts to tests by naming convention** (`sandbox/x.sh` → `tests/test_x.sh`). Rejected: one test often covers several files, and network tests cover config spread across many paths.
- **A central coverage map file.** Rejected: it drifts from the tests. Keeping the `Covers:` line inside the test keeps the claim next to the code that backs it.
- **Enforcing red-first by recording test runs.** Deferred: more machinery. Presence covers the most common failure, which is no test at all.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-11-27: Accepted
- 2026-11-27: Superseded by [0018](0018-test-files-end-in-test.md)
