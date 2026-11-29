# 0034. Install bats from its GitHub tags through pnpm

- **Date:** 2026-11-28
- **Area:** testing
- **Deciders:** Repository owner
- **Supersedes:** [0029](0029-pin-pnpm-without-corepack.md)

## Context

[0029](0029-pin-pnpm-without-corepack.md) (like [0025](0025-install-bats-with-pnpm.md) before it) made bats-core, bats-support, bats-assert and bats-file pnpm `devDependencies`, downloaded from the npm registry, and said each library's availability on npm would be checked when it was built. Checked on 2026-11-28:

- **`bats`** on npm stops at 1.13.0. The repository uses 1.14.0.
- **`bats-file`** on npm is `0.0.1-security`, npm's placeholder for a package that was taken down for security reasons. It must never be installed.
- `bats-support` 0.3.0 and `bats-assert` 2.2.4 are on npm.

The vendored copy in `vendor/bats/` has also stopped working on macOS and Linux: its files were committed from Windows without the execute bit, so `tests/run-all.sh` and `scripts/check-red.sh` can't run it.

## Decision

Everything in 0029 stays (pnpm pinned by `packageManager`, no corepack, `pnpm install --frozen-lockfile`, Biome from npm), except where bats comes from:

- **bats-core, bats-support, bats-assert and bats-file are pnpm `devDependencies` from their official GitHub release tags**: `github:bats-core/bats-core#v1.14.0`, `github:bats-core/bats-support#v0.3.0`, `github:bats-core/bats-assert#v2.2.4` and `github:bats-core/bats-file#v0.4.0`. These are the same tags and commits as the vendored copy.
- **`pnpm-lock.yaml` pins each one to its commit and integrity hash.** pnpm downloads them from GitHub (`codeload.github.com`), not from the npm registry.
- **No bats package comes from the npm registry.** In particular, never the npm `bats-file` package.
- `tests/run-all.sh` runs `node_modules/.bin/bats`, `tests/helpers/common.bash` loads the libraries from `node_modules/`, and `scripts/check-red.sh` runs the same bats. Each one fails with a message saying to run `pnpm install --frozen-lockfile` when `node_modules/` is missing; `check-red.sh` must never report a test as red only because bats couldn't run.
- **`vendor/bats/` is deleted.** Updating a library means changing its tag in `package.json` and reviewing the lockfile diff.

## Consequences

- One source of truth for every development tool: `package.json` and `pnpm-lock.yaml`. The bats files get the right permissions on every OS.
- `pnpm install` needs GitHub as well as the npm registry. Neither is allowlisted for the sandbox; this is only about the host.
- Upstream's bats-file v0.4.0 tag still says `0.2.0` in its own `package.json`, so pnpm prints 0.2.0. The lockfile's commit (`13ad5e2`) is what counts.
- GitHub tags can be moved by their owners. The lockfile's commit and integrity hash catch that: an install fails rather than taking different code.

## Alternatives considered

- **bats 1.13.0 from npm, and only bats-file from GitHub.** Rejected by the repository owner: a downgrade, and two sources.
- **npm only, dropping bats-file.** Rejected: it removes an assertion library that 0019 chose.
- **Keep `vendor/bats/` and fix the file modes.** Rejected in 0025: the owner doesn't want vendored code.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-11-28: Accepted
