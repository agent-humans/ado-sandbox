#!/usr/bin/env bats
# shellcheck disable=SC2016  # the fixtures write a literal, unquoted $1 on purpose
# Requirement: AGENTS.md conventions (shell scripts must pass ShellCheck) and
# decision 0035: scripts/check-shell.sh runs ShellCheck 0.10+, installed on the
# host, on every shell file git tracks, and fails when it finds anything, or
# when ShellCheck is missing or too old.
# Covers: scripts/check-shell.sh

setup() {
  load helpers/common
  command -v shellcheck >/dev/null 2>&1 || fail "ShellCheck isn't installed (decision 0035), so this test can't run"
  T="$(make_repo scripts/check-shell.sh)"
  git -C "$T" init -q
  printf '#!/usr/bin/env bash\nset -euo pipefail\necho "ok"\n' > "$T/clean.sh"
  git -C "$T" add -A
}

shell_check() { bash "$T/scripts/check-shell.sh" "$@"; }
track() { git -C "$T" add -A; }
fake_shellcheck() { # <version>: a stand-in that reports that version
  mkdir -p "$T/fake"
  printf '#!/usr/bin/env bash\necho "ShellCheck - shell script analysis tool"\necho "version: %s"\n' "$1" > "$T/fake/shellcheck"
  chmod +x "$T/fake/shellcheck"
}

@test "the real repository passes ShellCheck" {
  run bash "$REPO_ROOT/scripts/check-shell.sh"
  assert_success
  assert_output --partial "check-shell: OK"
}

@test "a clean copy passes" {
  run shell_check
  assert_success
  assert_output --partial "check-shell: OK"
}

@test "a shell script with a finding fails, naming the file and the rule" {
  printf '#!/usr/bin/env bash\necho $1\n' > "$T/bad.sh"
  track
  run shell_check
  assert_failure 1
  assert_output --partial "bad.sh"
  assert_output --partial "SC2086"
}

@test "bats test files are checked too" {
  printf '#!/usr/bin/env bats\n@test "x" {\n  echo $1\n}\n' > "$T/bad-test.bats"
  track
  run shell_check
  assert_failure 1
  assert_output --partial "bad-test.bats"
}

@test "files git doesn't track are not checked" {
  printf '#!/usr/bin/env bash\necho $1\n' > "$T/scratch.sh"
  run shell_check
  assert_success
}

@test "without ShellCheck it fails and says how to install it" {
  SHELLCHECK="$T/no-such-shellcheck" run shell_check
  assert_failure 1
  assert_output --partial "brew install shellcheck"
}

@test "a ShellCheck older than 0.10 fails" {
  fake_shellcheck 0.9.0
  SHELLCHECK="$T/fake/shellcheck" run shell_check
  assert_failure 1
  assert_output --partial "0.10"
}

@test "ShellCheck 0.10.0 is new enough" {
  fake_shellcheck 0.10.0
  SHELLCHECK="$T/fake/shellcheck" run shell_check
  assert_success
}
