# 0025. Install bats-core and its libraries with pnpm

- **Date:** 2026-11-27
- **Area:** testing
- **Deciders:** Repository owner
- **Supersedes:** [0019](0019-bats-core-for-tests.md)

## Context

[0019](0019-bats-core-for-tests.md) chose bats-core, and vendored it with its libraries at pinned tags in `vendor/bats/`. It rejected npm because of "different versions on different machines". The repository owner considers vendoring the wrong approach, and wants the test dependencies managed by a package manager, pnpm. A lockfile pins exact versions, which answers 0019's objection about version drift.

## Decision

- **bats-core, bats-support, bats-assert and bats-file are pnpm `devDependencies`** in a root `package.json`, with exact versions pinned by a committed `pnpm-lock.yaml`. `node_modules/` is git-ignored.
- **pnpm is pinned** by the `packageManager` field in `package.json`, and enabled through **corepack** (`corepack enable`), so every machine uses the same pnpm.
- **Installing:** `pnpm install --frozen-lockfile`, once per clone and again after the lockfile changes. It downloads from the npm registry.
- `tests/run-all.sh` runs bats from `node_modules`, and `tests/helpers/common.bash` loads the libraries from there. When `node_modules` is missing, both fail with a message that says to run `pnpm install`.
- **`vendor/bats/` is deleted.** There is one source of truth: `package.json` plus `pnpm-lock.yaml`.
- **Everything else from 0019 stays:** bats-core as the only test language, `<name>-test.bats` names, requirement-sentence test names, the assertion libraries, `tests/helpers/common.bash`, the `docker` tag and `require_docker`, tests on the host, the runner tested through `--plan`, and the coverage enforcement.
- **Transition:** until this is built, test-first, the tests keep running from `vendor/bats/`.

## Consequences

- Updating bats is a normal dependency bump (`pnpm update`), reviewed through the lockfile diff.
- **New host requirements:** Node.js (with corepack) and pnpm, on top of Bash, Docker and Python 3. `scripts/doctor.sh` should report them.
- **A first install needs the network.** A fresh clone can't run tests offline until `pnpm install` has run once.
- Every artifact that refers to `vendor/bats/` has to change, test first: `tests/run-all.sh`, `tests/helpers/common.bash`, `scripts/check-red.sh` (its throwaway copies need the installed libraries), `scripts/check-guards.sh` and `scripts/doctor.sh`, and the tests that cover them. `check-docs.sh` exempts `vendor/`, so that exemption needs to cover `node_modules/` instead.
- Each library has to be published on npm at the pinned version. That is checked when this is built.
- pnpm's bin shims must run in Git Bash on Windows. That is also checked when this is built.

## Alternatives considered

- **Keep vendoring (0019).** Rejected by the repository owner.
- **npm or yarn.** The repository owner chose pnpm.
- **Keep `vendor/bats/` as a fallback beside pnpm.** Rejected: two copies to keep in sync.
- **`npm install -g pnpm`.** Rejected in favor of corepack, which pins the pnpm version in the repository.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-11-27: Accepted
- 2026-11-28: Superseded by [0030](0030-bats-from-github-tags-standalone-pnpm.md)
