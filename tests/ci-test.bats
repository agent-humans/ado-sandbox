#!/usr/bin/env bats
# Requirement: decision 0036. Every agent and human gets the same checks the
# Claude Code hooks run: a CI workflow runs the whole suite and every checker
# on each push and pull request (closes progress.md known issue 1 for CI).
# Covers: .github/workflows/*

WF="$BATS_TEST_DIRNAME/../.github/workflows/checks.yml"

setup() {
  load helpers/common
}

@test "the workflow runs on pushes and pull requests" {
  assert_file_exists "$WF"
  run grep -E '^on:|^  (push|pull_request):' "$WF"
  assert_output --partial "push:"
  assert_output --partial "pull_request:"
}

@test "the workflow installs the pinned test dependencies with the lockfile" {
  run grep -F 'pnpm install --frozen-lockfile' "$WF"
  assert_success
}

@test "the workflow unpacks downloads outside the checkout, so check-docs sees no new files" {
  run grep -E '\| *tar ' "$WF"
  assert_success
  assert_output --partial "-C \"\$RUNNER_TEMP\""
  run grep -F 'sudo install ' "$WF"
  assert_output --partial "\"\$RUNNER_TEMP/shellcheck-"
}

@test "the workflow runs the whole suite and every checker" {
  local c
  for c in 'tests/run-all.sh' 'scripts/check-docs.sh' 'scripts/check-tests.sh --all' \
           'scripts/check-guards.sh' 'scripts/check-conventions.sh' 'scripts/check-red.sh --all' \
           'scripts/check-lint.sh' 'scripts/check-shell.sh'; do
    run grep -F -- "$c" "$WF"
    assert_success
  done
}
