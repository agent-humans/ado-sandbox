# 0035. Install ShellCheck on the host, at least version 0.10

- **Date:** 2026-11-28
- **Area:** dev-experience
- **Deciders:** Repository owner
- **Supersedes:** none

## Context

`AGENTS.md` requires every shell script to pass `shellcheck`, and the verify-change skill lists it. It had never been installed on either machine, so no script had been checked, and every merge under [0031](0031-work-in-worktrees-merge-locally.md) carried that gap. Biome and bats are pinned through pnpm ([0030](0030-lint-and-format-with-biome.md), [0034](0034-install-bats-from-github-tags.md)), so pnpm was the first option. But ShellCheck has no official npm package: the npm package `shellcheck` is a third-party wrapper that downloads the binary when first used. And ShellCheck is a compiled Haskell program, so its GitHub tags hold source code, not something pnpm can install the way it installs bats.

## Decision

- **ShellCheck is installed on the host**, through the OS package manager: `brew install shellcheck` on macOS, `winget install koalaman.shellcheck` or `scoop install shellcheck` on Windows, `apt install shellcheck` on Linux. Never through npm.
- **Minimum version 0.10.** Versions may differ between machines above that.
- **`scripts/check-shell.sh` runs it** on every shell file git tracks (`*.sh`, `*.bash`, `*.bats`), following sourced files (`-x`). It fails when ShellCheck finds anything, when ShellCheck is missing, or when it is older than 0.10, with a message that says how to install it. The verify-change skill runs it.
- A finding is fixed in the code. A `# shellcheck disable=SCnnnn` comment is allowed only for an intended pattern, with a reason on the same line.

## Consequences

- Shell scripts get checked, and the 0031 merge gate no longer has a check that can't run, once ShellCheck is installed.
- Each machine installs ShellCheck itself. `scripts/doctor.sh` reports it.
- Two machines can run different ShellCheck versions, so a newer one may find something an older one didn't. The minimum version limits the drift.
- Once Docker runs, a pinned ShellCheck in a container is possible. That would need its own decision.

## Alternatives considered

- **The npm `shellcheck` wrapper.** Rejected: a third-party package that downloads a binary at run time, the kind of supply-chain risk 0034 avoids.
- **ShellCheck from GitHub through pnpm.** Not possible: the repository holds Haskell source, not an installable package.
- **A container with a pinned ShellCheck.** Not now: Docker isn't running on either machine.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-11-28: Accepted
