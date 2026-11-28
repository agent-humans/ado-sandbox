# 0023. Guard the enforcement, prove tests can fail, and track every change

- **Date:** 2026-11-27
- **Area:** testing
- **Deciders:** Repository owner
- **Supersedes:** none

## Context

A review of what a new session would miss found that the enforcement from [0015](0015-enforce-docs-rules-with-checks.md), [0016](0016-test-first.md) and [0021](0021-failures-are-implementation-failures.md) could fail quietly:

- **Hooks could be switched off.** The hooks in `.claude/settings.json`, the docs tooling (`check-docs.sh`, `docs-hook.sh`) and `tests/artifact-paths.txt` had no tests, so a session could delete a hook, drop a check or un-list an artifact, and nothing would notice.
- **Code-only sessions skipped the handoff.** progress.md only had to be newer than other docs, so a session that changed only code could end with a stale handoff.
- **Weak tests passed the check.** Test presence was enforced, but not whether a test can fail. A vacuous assertion was written and only caught by inspection.
- **There was no git.** Append-only rules couldn't be checked, and changes couldn't be reviewed or undone.

## Decision

- **The repository is under git.** `scripts/check-docs.sh` therefore enforces append-only decision records through `git diff HEAD`.
- **All of `scripts/*` and `.claude/settings.json` are artifacts**, each covered by a bats test, including `tests/check-docs-test.bats`, `tests/docs-hook-test.bats` and `tests/guards-test.bats`.
- **Guards.** `scripts/check-guards.sh` verifies three things:
  - `.claude/settings.json` is valid JSON and configures every required hook;
  - `tests/artifact-paths.txt` keeps its required patterns (`Dockerfile`, `compose.yaml`, `proxy/*`, `sandbox/*`, `bin/*`, `scripts/*`, `.claude/settings.json`);
  - the enforcement files and the vendored bats exist.

  It runs as a Stop hook (blocking, exit 2) and as a SessionStart hook (a warning in the new session).
- **Red proof.** `scripts/check-red.sh <test>|--all` copies the repository to a throwaway folder, deletes the artifacts a test covers, runs the test, and requires it to fail. A test that still passes without its artifacts can't fail, so it proves nothing. Run it after writing a test, and on the whole suite before finishing a change. It's too slow for a hook (about a minute for the suite).
- **Any change counts.** progress.md must be newer than every changed file in the repository: docs, code, tests, settings. The exceptions are `.git/`, `vendor/`, `*.local.*` files, and the append-only history files `docs/session-log.md` and `docs/failures.md`.

## Consequences

- Switching off a guard now fails the end of the turn, warns the next session, and shows in `git diff`.
- An agent can still edit a guard and its test together, on purpose. That shows up in review and in git history; it isn't silent.
- `check-red.sh` proves tests can fail, not that they test the right thing. Reading the test is still required.
- Every session ends with an updated progress.md, even if it only touched code.

## Alternatives considered

- **Protecting the files with permission deny rules.** Rejected: they block legitimate maintenance too, and don't cover shell writes.
- **Running the red proof in a hook.** Rejected: too slow for every stop. It belongs in the verification steps instead.
- **Recording red runs in a ledger.** Rejected: it depends on the agent running tests in the right order. Deleting the artifacts proves the same thing at any time.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-11-27: Accepted
