# Failures

The append-only log of **failed implementation attempts**: tries to meet a requirement that didn't work (decision 0021). It is not a log of every failed command.

1. **Automatic:** `scripts/hooks/failure-hook.sh` adds a line when a test run fails after an artifact the test covers has changed (a failed green attempt). Expected red runs aren't recorded.
2. **By hand:** when you abandon an approach, revert an attempt, or can't meet a requirement, run `bash scripts/hooks/failure-hook.sh note "<requirement or test>" "<what was tried and why it failed>"`.
3. When an entry teaches something, append an indented `- Lesson:` line under it. Never edit or delete lines, and never paste secrets.

Format: `- <UTC time> · implementation · <test> → <changed artifacts> · <first failing line>`, or `- <UTC time> · <requirement> · <what was tried>` for entries written by hand.

<!-- Append only. New lines go at the bottom; never edit or delete lines. -->

- 2026-11-29 02:51Z · implementation · tests/check-docs-test.bats → scripts/check-docs.sh, scripts/docs-stale-terms.txt · env: /Users/akash/orca/workspaces/ado-sandbox/whelk/vendor/bats/bats-core/libexec/bats-core/bats: Permission denied
- 2026-11-29 02:51Z · implementation · tests/check-docs-test.bats → scripts/check-docs.sh, scripts/docs-stale-terms.txt · not ok 1 a minimal valid repository passes
  - Lesson: both entries are false: baseline runs in a fresh macOS worktree, before any artifact had changed. The failure rule (0021) uses timestamps, so fresh checkout times look like edits; the real causes were the vendored bats lacking the executable bit and BSD `touch`. See progress.md known issues 3 and 9.
- 2026-11-29 03:07Z · implementation · tests/deps-test.bats → package.json, pnpm-lock.yaml · not ok 4 node_modules is git-ignored
  - Lesson: a fault in the test, not the artifact. pnpm makes `node_modules/<package>` a symlink, and `git check-ignore` refuses paths inside a symlink ("beyond a symbolic link"). Check `node_modules` itself.
