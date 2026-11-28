#!/usr/bin/env bats
# Requirement: AGENTS.md "Test first"; decisions 0016, 0019 and 0021. An
# artifact can't be written unless a tests/**/<name>-test.bats file declares
# that it covers it. Hook blocks are not recorded as failures.
# Covers: scripts/check-tests.sh .claude/hooks/tests-hook.sh

setup() {
  load helpers/common
  T="$(make_repo scripts/check-tests.sh .claude/hooks/tests-hook.sh .claude/hooks/failure-hook.sh tests/artifact-paths.txt)"
  mkdir -p "$T/sandbox" "$T/docs"
  # The copied scripts are artifacts themselves: cover them as the real repo does.
  printf '# Covers: scripts/* .claude/hooks/*\n' > "$T/tests/tooling-test.bats"
}

check() { bash "$T/scripts/check-tests.sh" "$@"; }
cover() { mkdir -p "$(dirname "$T/tests/$1")"; printf '# Covers: %s\n' "$2" > "$T/tests/$1"; }
hook() { printf '{"tool_name":"Write","tool_input":{"file_path":"%s"}}' "$2" | bash "$T/.claude/hooks/tests-hook.sh" "$1"; }
stop_hook() { printf '%s' "$1" | bash "$T/.claude/hooks/tests-hook.sh" stop; }
break_checker() { printf '#!/usr/bin/env bash\necho "syntax error near unexpected token" >&2\nexit 2\n' > "$T/scripts/check-tests.sh"; }

# --- check-tests.sh with paths ---

@test "a path that isn't an artifact needs no test" {
  run check docs/notes.md
  assert_success
}

@test "an artifact with no covering test is refused, with instructions" {
  run check sandbox/entrypoint.sh
  assert_failure 1
  assert_output --partial "sandbox/entrypoint.sh"
  assert_output --partial "Covers:"
}

@test "an artifact covered by a matching test is allowed" {
  cover sandbox-test.bats 'sandbox/*'
  run check sandbox/entrypoint.sh
  assert_success
}

@test "an absolute path inside the repository is understood" {
  cover sandbox-test.bats 'sandbox/*'
  run check "$T/sandbox/entrypoint.sh"
  assert_success
}

@test "a Windows path inside the repository is understood" {
  require_windows
  cover sandbox-test.bats 'sandbox/*'
  run check "$(win_path "$T/sandbox/entrypoint.sh")"
  assert_success
}

@test "a test covering other paths doesn't count" {
  cover sandbox-test.bats 'sandbox/*'
  run check Dockerfile
  assert_failure 1
}

@test "a test in a subfolder counts" {
  cover sub/compose-test.bats compose.yaml
  run check compose.yaml
  assert_success
}

@test "Covers lines in files that aren't tests don't count" {
  printf '# Covers: Dockerfile\n' > "$T/tests/fixtures-not-a-test.txt"
  run check Dockerfile
  assert_failure 1
}

@test "plain Bash *-test.sh files don't count (tests are bats, decision 0019)" {
  cover docker-test.sh Dockerfile
  run check Dockerfile
  assert_failure 1
}

@test "Python *-test.py files don't count" {
  cover docker-test.py Dockerfile
  run check Dockerfile
  assert_failure 1
}

@test "old-style test_* files don't count" {
  cover test_docker.bats Dockerfile
  run check Dockerfile
  assert_failure 1
}

@test "*-test.bats files under tests/fixtures/ don't count" {
  cover fixtures/docker-test.bats Dockerfile
  run check Dockerfile
  assert_failure 1
}

@test "Covers globs aren't expanded against files on disk" {
  cover sandbox-test.bats 'sandbox/*'
  touch "$T/sandbox/entrypoint.sh"
  run check sandbox/run-pipeline.py
  assert_success
}

# --- check-tests.sh --all ---

@test "--all passes when every artifact is covered" {
  cover sandbox-test.bats 'sandbox/*'
  touch "$T/sandbox/entrypoint.sh"
  run check --all
  assert_success
}

@test "--all fails on an uncovered artifact and names it" {
  mkdir -p "$T/bin" && touch "$T/bin/run-sandbox"
  run check --all
  assert_failure 1
  assert_output --partial "bin/run-sandbox"
}

# --- tests-hook.sh ---

@test "pre hook blocks writing an uncovered artifact" {
  run hook pre "$T/Dockerfile"
  assert_failure 2
}

@test "a blocked write is not recorded in docs/failures.md" {
  run hook pre "$T/Dockerfile"
  assert_file_not_exists "$T/docs/failures.md"
}

@test "pre hook allows writing a covered artifact" {
  cover sandbox-test.bats 'sandbox/*'
  run hook pre "$T/sandbox/run-pipeline.py"
  assert_success
}

@test "pre hook ignores paths that aren't artifacts" {
  run hook pre "$T/docs/notes.md"
  assert_success
}

@test "pre hook allows writing a test file" {
  run hook pre "$T/tests/new-test.bats"
  assert_success
}

@test "stop hook blocks while an artifact is uncovered, without recording it" {
  mkdir -p "$T/bin" && touch "$T/bin/run-sandbox"
  run stop_hook '{}'
  assert_failure 2
  assert_file_not_exists "$T/docs/failures.md"
}

@test "stop hook doesn't block twice in a row" {
  mkdir -p "$T/bin" && touch "$T/bin/run-sandbox"
  run stop_hook '{"stop_hook_active": true}'
  assert_success
}

@test "pre hook lets writes through, with a warning, when the checker crashes" {
  break_checker
  run hook pre "$T/scripts/check-tests.sh"
  assert_success
  assert_output --partial "check-tests.sh is broken"
}

@test "stop hook blocks when the checker crashes" {
  break_checker
  run stop_hook '{}'
  assert_failure 2
  assert_output --partial "check-tests.sh is broken"
}
