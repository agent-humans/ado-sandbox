---
branch: unknown
worktree: unknown
base: unknown
head: unknown
agent: unknown
machine: unknown
status: merged
decisions: []
session: session-log-18
---

## Goal

Migrated from `docs/session-log.md` (decision 0033), entry 18 of 29:

### 2026-11-28: Session 5, continued (bats from pnpm: decision 0034)

## Done

- The owner asked to fix the vendored bats. Checked npm first, as 0025 and 0029 required: `bats` there stops at 1.13.0, and `bats-file` is `0.0.1-security`, npm's placeholder for a package taken down for security reasons. The owner chose GitHub tags through pnpm. Decision **0034** supersedes 0029: bats-core v1.14.0, bats-support v0.3.0, bats-assert v2.2.4 and bats-file v0.4.0 from `github:bats-core/...` tags, pinned to the same commits as `vendor/bats/VERSIONS` by the lockfile; no bats package from the npm registry.
- Test-first, worktree `bats-pnpm`:
  - the new `tests/bats-deps-test.bats` (8 tests: GitHub specifiers, commit pins with integrity, nothing from the npm registry, Bats 1.14.0 from `node_modules`, vendor gone, `run-all.sh` and `common.bash` say "pnpm install" when it's missing): red 7 of 8 (the npm-registry guard already held);
  - `check-red-test.bats` gained "without node_modules it fails and says to run pnpm install, instead of reporting red". Before, a missing bats made every test look red;
  - doctor (bats from `node_modules`, missing with "pnpm install") and guards (`package.json` and `pnpm-lock.yaml` replace the vendored bats as enforcement files): red, then green.
  - My replace in `failure-hook-test.bats` dropped a space (`node_modules/.bin/batstests/...`), which turned 6 tests red. Fixed the strings; the hook was fine. The doctor regexes first matched across lines (bash's `.` matches newlines); they now grep single lines.
- Green: `tests/run-all.sh` 152/152 on macOS with the real runner, and `scripts/check-red.sh --all` proves all 10 files red. Neither could run on macOS before. Biome, coverage and guards pass. `vendor/bats` added to the stale terms; it caught two mentions in architecture and progress.md.
- Not verified: Windows (no pnpm there yet, so pnpm's bats shim in Git Bash is untested), shellcheck, Docker.
- **Shell writes:** `pnpm install` (lockfile and `node_modules/`), and `git rm -r vendor`, because Edit and Write can't delete files.
- **ShellCheck (decision 0035),** same branch, since the 0031 merge gate couldn't pass without it. The owner chose host install over pnpm: npm's `shellcheck` is a third-party wrapper that downloads the binary, and ShellCheck's GitHub tags are Haskell source. Installed 0.11.0 with Homebrew (owner approved).
  - First run over the 23 tracked shell files: 5 findings, all intended patterns (literal backticks and a literal backslash in single quotes, two unused placeholder variables).
  - Test-first: the new `tests/check-shell-test.bats` (8 tests: real repo, clean copy, a finding names file and rule, `.bats` files checked, untracked files skipped, missing ShellCheck says how to install, older than 0.10 fails, 0.10.0 passes): red 8/8, then 7/8 after `scripts/check-shell.sh`, with the real-repository test red on the 5 findings.
  - Fixes: placeholders renamed to `_`; `disable` comments with a reason for the intended patterns. The check then caught my first `disable` comment in an invalid place (in front of `done`, not the `while` loop), and a second unused loop variable the parse error had hidden.
  - Green: `check-shell.sh` OK on 25 files; suite 160/160; `check-red.sh --all` 11/11 red; docs, guards, coverage and lint pass. AGENTS.md (the shell convention, 99 lines), verify-change step 6, the decisions index and architecture §9 updated.

## Verified and not verified

Not recorded separately in the session log. See Done.

## Failed attempts

None recorded in this entry.

## Learned

See Done.

## Handoff

None: migrated from the session log, whose entries had no handoff of their own.

## Shell writes

See Done; none recorded otherwise.
