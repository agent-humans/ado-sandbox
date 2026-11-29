# 0029. Pin pnpm with `packageManager`, without corepack

- **Date:** 2026-11-28
- **Area:** testing
- **Deciders:** Repository owner
- **Supersedes:** [0025](0025-install-bats-with-pnpm.md)

## Context

[0025](0025-install-bats-with-pnpm.md) made pnpm the package manager for the test dependencies, and enabled it through corepack (`corepack enable`). Node.js 25 and later no longer ship corepack. The owner's Windows machine has Node 25, and the macOS machine got Node 26 from Homebrew, so `corepack enable` isn't available on either. pnpm 10 and later read the `packageManager` field themselves and switch to the pinned version, so corepack isn't needed to pin it. The repository owner also wants pnpm at the root to manage the linter ([0030](0030-lint-and-format-with-biome.md)), not only bats.

## Decision

Everything in 0025 stays, except how pnpm is installed:

- **pnpm is the repository's package manager**, with a root `package.json` and a committed `pnpm-lock.yaml`. `node_modules/` is git-ignored. Its `devDependencies` are the development tools: bats-core, bats-support, bats-assert and bats-file (0025), and Biome (0030), each pinned to an exact version.
- **pnpm is pinned by the `packageManager` field** in `package.json`, and pnpm itself switches to that version. **Corepack isn't used.**
- **Installing pnpm:** any way that puts pnpm 10 or later on `PATH`, for example `brew install pnpm` on macOS, or pnpm's standalone installer or `npm install -g pnpm` on Windows. Downloading it needs the owner's approval, like any other download.
- **Installing the dependencies:** `pnpm install --frozen-lockfile`, once per clone and again after the lockfile changes. It downloads from the npm registry.
- The rest of 0025 is unchanged: `tests/run-all.sh` and `tests/helpers/common.bash` load bats from `node_modules`, they fail with a "run pnpm install" message when it's missing, and `vendor/bats/` is deleted once that's built, test first.

## Consequences

- The same commands work on every machine, whichever Node version is installed.
- Each machine installs pnpm itself; the repository can't do it. `scripts/doctor.sh` should report node and pnpm.
- pnpm may download the pinned version the first time it runs in the repository.
- The bats move is still to be built, test first. Until then the tests run from `vendor/bats/`.

## Alternatives considered

- **Keep corepack (0025), installed with `npm install -g corepack`.** Rejected: one more tool to install, only to pin a version that pnpm already pins.
- **`npm` or `yarn`.** The repository owner chose pnpm in 0025.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-11-28: Accepted
- 2026-11-28: Superseded by [0034](0034-install-bats-from-github-tags.md)
