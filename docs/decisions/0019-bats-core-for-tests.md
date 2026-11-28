# 0019. Write all tests in bats-core, as `<name>-test.bats`

- **Date:** 2026-11-27
- **Area:** testing
- **Deciders:** Repository owner
- **Supersedes:** [0018](0018-test-files-end-in-test.md)

## Context

[0018](0018-test-files-end-in-test.md) allowed tests in plain Bash (`*-test.sh`) or Python `unittest` (`*-test.py`). Plain Bash tests are wordy and fragile: quoting, Windows path conversion and hand-made assertion helpers all caused trouble while building `check-tests-test.sh`. Python unittest needed a second language and file-by-file runs, because hyphenated names can't be discovered. The repository owner wanted one general-purpose, human-friendly test language, and chose bats-core.

## Decision

- **All tests are written in [bats-core](https://github.com/bats-core/bats-core)**, the Bash Automated Testing System. Test files are named **`<name>-test.bats`**, under `tests/` and outside `tests/fixtures/`. No other file names count as tests.
- Test cases are named as requirement sentences: `@test "a host not on the allowlist is blocked"`.
- Assertions come from **bats-support**, **bats-assert** and **bats-file**. Shared helpers live in `tests/helpers/common.bash`.
- bats-core and its libraries are **vendored at pinned release tags** in `vendor/bats/`, with the versions recorded in `vendor/bats/VERSIONS`. Nobody installs anything, the same versions run everywhere, and it works in Git Bash on Windows. Updating them is a deliberate change.
- Tests run on the **host** and drive `docker compose`. Tests that need Docker are tagged `docker` and call `require_docker`, which skips them with a visible reason when Docker isn't available. A skipped test counts as unverified, never as passed.
- The pipeline runner is tested **through its command line**, including a `--plan` mode that validates and prints the plan without running anything. There are no Python unit tests.
- Everything else from 0017 and 0018 stays:
  - `tests/artifact-paths.txt` lists the artifacts;
  - a test declares coverage with `# Covers: <glob>...`;
  - `scripts/check-tests.sh` and the hooks refuse uncovered artifacts;
  - a crashing checker lets writes through with a warning, while the Stop hook keeps blocking.

**Transition:** until bats is vendored, `tests/check-tests-test.sh` (plain Bash, with `tests/lib/assert.sh`) stays, and the checker still accepts it. Vendoring bats, porting that test to `tests/check-tests-test.bats`, and then restricting the checker to `*-test.bats` are done test-first, in that order.

## Consequences

- One test language for everything: readable test names, ready-made assertions, and TAP or JUnit output for CI later.
- Tests can be selected by tag (for example, everything except `docker`) for a fast loop.
- Runner internals are only reachable through the command line, which keeps the tests about behavior, not implementation. The runner must expose `--plan`.
- Vendored code (`vendor/bats/`) lives in the repository and must be updated on purpose.
- bats on Windows runs under Git Bash. Windows paths in tests still need care, but the helpers handle that in one place.

## Alternatives considered

- **Plain Bash with home-made helpers (0018).** Rejected: wordy, fragile, with weak failure output.
- **Python with pytest.** Readable and powerful, but it adds a host dependency and a second language beside the shell-centric sandbox. The repository owner chose bats-core.
- **Gherkin (pytest-bdd or behave).** Rejected: a step-definition layer to maintain, with no non-engineer readers to justify it.
- **Installing bats with apt, npm or Homebrew.** Rejected: different versions on different machines, and it doesn't work the same on Windows.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-11-27: Accepted
- 2026-11-27: Superseded by [0025](0025-install-bats-with-pnpm.md) (bats is installed with pnpm instead of vendored; everything else stays)
