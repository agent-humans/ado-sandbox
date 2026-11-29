# 0030. Install bats with pnpm from GitHub tags, with pnpm installed by itself

- **Date:** 2026-11-28
- **Area:** testing
- **Deciders:** Repository owner
- **Supersedes:** [0025](0025-install-bats-with-pnpm.md)

## Context

[0025](0025-install-bats-with-pnpm.md) moved bats-core and its libraries from `vendor/bats/` to pnpm, installed from the npm registry, with pnpm provided by corepack. It said each library had to be checked on npm at its pinned version when this was built. Checking it on 2026-11-28 found:

- **bats-file isn't on npm.** The `bats-file` name is an npm security holding package: npm removed what was published under it.
- **npm's bats-core is behind.** The latest on npm is 1.13.0; the vendored copy is 1.14.0.
- **npm's bats-support is a personal fork,** not published by the bats-core organization.
- **corepack is no longer bundled with Node.js** (from Node 25). It is missing on the owner's macOS machine (Node 26), where pnpm is installed by itself.

## Decision

- **bats-core, bats-support, bats-assert and bats-file are pnpm `devDependencies`** in a root `package.json`, each a git dependency on a release tag in the bats-core organization on GitHub: `github:bats-core/<repo>#<tag>`. The tags are the ones vendored before: bats-core v1.14.0, bats-support v0.3.0, bats-assert v2.2.4, bats-file v0.4.0. The committed `pnpm-lock.yaml` pins each to a commit. `node_modules/` is git-ignored.
- **pnpm is installed by itself,** not through corepack. The `packageManager` field in `package.json` names the expected pnpm version, and `scripts/doctor.sh` reports Node.js and pnpm, and notes when the installed pnpm differs from it.
- **Installing:** `pnpm install --frozen-lockfile`, once per clone and again after the lockfile changes. It downloads from GitHub (`codeload.github.com`).
- **Running:** `tests/run-all.sh` runs `node_modules/.bin/bats`, and `tests/helpers/common.bash` loads the libraries from `node_modules/`. When they're missing, both fail with a message that says to run `pnpm install`. `scripts/check-red.sh` refuses to run when bats can't start, instead of counting that as red.
- **`vendor/bats/` is deleted.** The other rules from 0025 and [0019](0019-bats-core-for-tests.md) stay.

## Consequences

- The tests use the same bats versions as before. Updating one means changing its tag in `package.json` and reviewing the lockfile diff.
- **Host requirements:** Node.js and pnpm (installed by the developer), on top of Bash, Docker and Python 3.
- **A first install needs the network,** to GitHub instead of the npm registry.
- Nothing forces the pnpm version: a different pnpm may still install, and `doctor.sh` only reports the difference.
- pnpm's bin shims must run in Git Bash on Windows. That is checked on the Windows machine.

## Alternatives considered

- **The npm registry, with bats-file from GitHub.** Rejected: mixed sources, bats-core 1.13.0 (a downgrade) and a forked bats-support.
- **The npm registry only, dropping bats-file.** Rejected: a downgrade, a fork, and rewriting 11 assertions.
- **Keep vendoring.** Rejected: the owner wants a package manager (0025).
- **Keep corepack as a separate global install.** Rejected: one more tool to install, now that Node no longer ships it.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-11-28: Accepted
