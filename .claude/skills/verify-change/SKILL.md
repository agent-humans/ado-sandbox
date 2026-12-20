---
name: verify-change
description: The definition of done for ci-sandbox. Use before calling any change done, committing, or reporting a change as verified. Lists every build, test and check that must pass, including every network boundary case.
---

# Verifying changes

Binding rules, moved out of `AGENTS.md` by decision [0028](../../../docs/decisions/0028-agents-md-index-under-100-lines.md). If anything here disagrees with `AGENTS.md`, `AGENTS.md` wins.

Before you call a change done (every test here was written before its artifact; see the [test-first skill](../test-first/SKILL.md)):

1. `docker compose build` succeeds for both the sandbox and the proxy.
2. `tests/network-test.bats` passes. It runs with a test allowlist that contains one known host. Inside the sandbox:
   - `curl https://<allowlisted host>` succeeds.
   - `curl https://<host not on the list>` fails with a proxy denial.
   - `curl --noproxy '*' https://<allowlisted host>` fails, because there is no direct route.
   - `curl https://<IP address>` fails, even when that address belongs to an allowlisted host.
   - `curl` to an allowlisted host on a port other than 80 or 443 fails.
   - A TLS connection through a `CONNECT` to an allowlisted host, with an SNI that isn't on the allowlist (for example `curl --connect-to`), is terminated. One with no SNI is terminated too.
   - As root, through `sudo`, unsetting the proxy variables still gets no direct access.
   - With an empty allowlist, every outbound request fails.
3. `tests/sudo-test.bats` passes. The step user isn't root (`id -u` is not 0), `sudo -n true` succeeds, and `sudo dpkg -i` can install a small local `.deb` test fixture.
4. Building with each optional build arg set to `true` still succeeds. For a quick check, at least build with all of them enabled at once. A change to either Dockerfile must build on both `linux/amd64` and `linux/arm64` (natively, or the other one with `docker buildx build --platform`). If you could build only one, say which.
5. `tests/pipeline-test.bats` and `tests/runner-test.bats` pass. Every example and every pipeline in `examples/pipelines/` produces the expected exit code and output. The tests include a deliberately failing step, a pipeline with a `task:` step that must be rejected before anything runs, and a two-job pipeline showing that the second job doesn't see the first job's installs or workspace changes, and that the host workspace is unchanged after the run.
6. `scripts/check-shell.sh` (ShellCheck 0.10+ on the host, [0035](../../../docs/decisions/0035-shellcheck-on-the-host.md)) passes on all shell scripts, and `scripts/check-lint.sh` (Biome, [0030](../../../docs/decisions/0030-lint-and-format-with-biome.md)) passes on every file type Biome supports.
7. `scripts/check-docs.sh` passes, including `scripts/gen-registries.sh --check` (the generated tables are current: [0055](../../../docs/decisions/0055-dated-decision-records-generated-registries.md)).
8. `scripts/check-tests.sh --all` and `scripts/check-guards.sh` pass, and `tests/run-all.sh` passes with no `docker` tests skipped.
9. `scripts/check-red.sh --all` passes: every test fails without its artifacts.

If you cannot run Docker in your environment, say so explicitly. Do not claim the change is verified.

Then commit at the end of the change, once all checks pass, with the attribution trailer. Work happens in a worktree on its own branch, never on `main` ([0031](../../../docs/decisions/0031-work-in-worktrees-merge-locally.md)):

1. Run every check above in the worktree, and commit there. Then fill in your session file, run `bash scripts/session.sh head`, and commit the session file ([0033](../../../docs/decisions/0033-one-file-per-session-no-shared-files.md)).
2. **Merge gate:** `bash scripts/session.sh check` passes in the worktree: the branch adds a filled-in session file whose `head` matches, and changes no other session's file. Merge the branch into local `main` (`git merge` from the main checkout) only when it and the checks pass. If a check can't run (for example, there's no Docker), say so, and don't merge without the owner's OK.
3. Run the checks again on `main` after the merge. If they fail, fix the problem in a worktree; don't commit on `main`. When `main` gained a decision record or a spec since your branch started, merge `main` into your branch in the worktree first. If the merge conflicts inside generated blocks, run `bash scripts/gen-registries.sh` there (it clears those conflicts), `git add` the files, and commit the merge; then push, so the pull request merges cleanly ([0055](../../../docs/decisions/0055-dated-decision-records-generated-registries.md), [2026-12-20-generated-table-merge-conflicts](../../../docs/decisions/2026-12-20-generated-table-merge-conflicts.md)).

Never push without being asked.
