# 0016. Write the test first, then the artifact that passes it

- **Date:** 2026-11-27
- **Area:** testing
- **Deciders:** Repository owner
- **Supersedes:** none

## Context

ci-sandbox makes promises that are easy to break quietly. For example: no route out except through the proxy ([0005](0005-egress-through-allowlist-proxy.md)), non-bash steps rejected before anything runs ([0012](0012-bash-only-steps.md)), and a non-root user with sudo ([0004](0004-non-root-user-with-sudo.md)). Most of the code will be written by AI agents across many sessions. A test written after the code tends to check what the code does, not what the requirement says. It can also pass by accident, because nobody saw it fail first.

## Decision

Every requirement gets a test before the artifact that meets it exists:

1. Write a test for the requirement. The test names its source: an `AGENTS.md` hard requirement, a section of `docs/architecture.md`, or a decision record.
2. Run it and see it **fail**, for the expected reason.
3. Write the smallest artifact that makes it pass. "Artifact" means anything that delivers behavior: Dockerfile, Compose file, proxy config, allowlist handling, scripts, wrappers, runner code.
4. Run it and see it **pass**, then run the whole suite.

Tests are never weakened, skipped or deleted to make an artifact pass. Changing a test requires a changed requirement, recorded first as `AGENTS.md` → decision record → docs. A bug fix starts with a test that reproduces the bug. The [test-first skill](../../.claude/skills/test-first/SKILL.md) guides agents through this.

Docs-only changes are covered by `scripts/check-docs.sh` ([0015](0015-enforce-docs-rules-with-checks.md)) and need no new test.

## Consequences

- Every requirement has a test that was seen failing, so a passing suite means the requirements are met, not only that the code runs.
- Tests trace back to requirements, so a changed requirement shows which tests must change.
- The work is slower at first, and some tests need Docker to run. When an agent can't run a test, it has to say so, and the change counts as unverified.
- Test first can't be checked mechanically after the fact. It's upheld by the skill, by the `docs/progress.md` session log (which records the red and green runs), and by review.

## Alternatives considered

- **Tests after the code.** Rejected: such tests tend to check the implementation instead of the requirement, and are never seen failing.
- **Tests only for the network boundary.** Rejected: the pipeline runner's behavior (rejecting tasks, conditions, exit codes) is just as easy to break.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-11-27: Accepted
