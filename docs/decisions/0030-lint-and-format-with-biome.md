# 0030. Lint and format with Biome

- **Date:** 2026-11-28
- **Area:** dev-experience
- **Deciders:** Repository owner
- **Supersedes:** none

## Context

Nothing checked the repository's non-shell files. The JSON configuration (`.claude/settings.json`, `.vscode/settings.json`, `package.json`, `biome.json`) was formatted by hand, and future JavaScript, TypeScript or CSS would have had no linter. The repository owner chose Biome, managed by pnpm at the repository root ([0029](0029-pin-pnpm-without-corepack.md)). Biome can't check shell, Python or YAML; shellcheck stays the shell linter. Biome 2.6 can format Markdown, but its formatter pads table separators (`| ---------- |`), against the `| --- |` style the update-docs skill requires, and applying it would rewrite decided decision records, which are append-only ([0026](0026-proposed-drafts-accepted-append-only.md)).

## Decision

- **Biome lints and formats every file type it supports, except Markdown**, using its defaults: JSON and JSONC now, plus JavaScript, TypeScript, CSS, GraphQL and HTML whenever those files appear. Unknown file types are skipped. Markdown (`**/*.md`) is excluded until the repository owner decides how Biome's Markdown formatting fits the docs rules.
- **`@biomejs/biome` is a pnpm `devDependency`,** pinned to an exact version in `package.json` and `pnpm-lock.yaml`.
- **The configuration is `biome.json`** at the root: Biome's recommended rules, indentation with 2 spaces, LF line endings, and files ignored by `.gitignore` skipped. `vendor/` is always excluded.
- **`scripts/check-lint.sh` runs `biome check`** on the whole repository, and `pnpm lint` runs the script. When Biome isn't installed, it fails with a message that says to run `pnpm install`. It never fixes files itself; run `pnpm exec biome check --write .` to apply fixes.
- **Enforcement:** a Claude Code Stop hook runs `scripts/check-lint.sh --hook stop`, and `scripts/check-guards.sh` requires that hook. `package.json`, `pnpm-lock.yaml` and `biome.json` are artifacts with a covering test (`tests/check-lint-test.bats`). The verify-change skill lists the check.

## Consequences

- Formatting and lint problems in supported files are caught before a turn ends, without anyone running a command.
- A fresh clone has to run `pnpm install` before finishing a Claude Code turn, or the Stop hook blocks.
- Biome covers only part of the repository. Shell, Python, YAML and Markdown still need their own checks.
- Biome's recommended rules can change between versions. Updating Biome is a reviewed lockfile change.

## Alternatives considered

- **Prettier and ESLint.** Two tools and two configurations, where Biome is one.
- **JSON only, for now.** Rejected by the repository owner in favor of every type Biome supports.
- **A check without a hook.** Rejected by the repository owner: every other check runs through hooks.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-11-28: Accepted
