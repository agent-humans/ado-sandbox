#!/usr/bin/env bats
# Requirement: AGENTS.md "Failed implementation attempts are recorded";
# decisions 0021 and 0033. The current session file's "Failed attempts"
# section records failed implementation attempts: a bats test run that fails
# after an artifact it covers has changed, or an entry written by hand.
# Expected red runs and other failures are not recorded. docs/failures.md is
# retired (shared-files spec, Acceptance 7).
# Covers: .claude/hooks/failure-hook.sh

setup() {
  load helpers/common
  T="$(make_repo .claude/hooks/failure-hook.sh scripts/session.sh)"
  mkdir -p "$T/docs" "$T/tests" "$T/sandbox" "$T/proxy"
  git -C "$T" init -q -b main
  git -C "$T" add -A && git -C "$T" -c user.name=t -c user.email=t@t commit -qm base
  git -C "$T" checkout -q -b feature
  export CI_SANDBOX_SESSION_ID=fh-1
  LOG="$T/no-session-file-yet"
  printf '#!/usr/bin/env bats\n# Covers: sandbox/*\n' > "$T/tests/entry-test.bats"
  printf '#!/usr/bin/env bats\n# Covers: proxy/*\n' > "$T/tests/net-test.bats"
}

record() {
  printf '%s' "$1" | bash "$T/.claude/hooks/failure-hook.sh" record
  find_log
}
note() {
  bash "$T/.claude/hooks/failure-hook.sh" note "$@"
  find_log
}
# find_log: points $LOG at this session's file, once it exists.
find_log() {
  local p
  p="$(bash "$T/scripts/session.sh" path)"
  [[ -n "$p" ]] && LOG="$T/$p"
  return 0
}
# failed_attempts: the lines of the session file's "Failed attempts" section.
failed_attempts() { awk '/^## Failed attempts$/ { on = 1; next } /^## / { on = 0 } on' "$LOG"; }
# bash_failed <command> <error>: a PostToolUseFailure payload for Bash.
bash_failed() {
  local cmd="${1//\\/\\\\}"
  record "{\"hook_event_name\":\"PostToolUseFailure\",\"tool_name\":\"Bash\",\"tool_input\":{\"command\":\"$cmd\"},\"error\":\"$2\"}"
}
entries() { failed_attempts 2>/dev/null | grep -cE '^- [0-9]{4}-' || true; }
artifact_newer_than_test() {
  touch "$T/sandbox/entrypoint.sh"
  touch -t 202101010000 "$T/tests/entry-test.bats"
  touch -t 202201010000 "$T/sandbox/entrypoint.sh"
}

# --- not recorded ---

@test "a failed command that isn't a test run is not recorded" {
  run bash_failed "ls docs/missing" "Exit code 2\nls: cannot access"
  assert_success
  assert_dir_not_exists "$T/agent-sessions"
}

@test "a failed edit is not recorded" {
  run record '{"tool_name":"Edit","tool_input":{"file_path":"AGENTS.md"},"error":"String to replace not found"}'
  assert_success
  assert_dir_not_exists "$T/agent-sessions"
}

@test "a red run where the artifact doesn't exist yet is not recorded" {
  run bash_failed "node_modules/.bin/bats tests/entry-test.bats" "not ok 1 entrypoint runs scripts"
  assert_success
  assert_dir_not_exists "$T/agent-sessions"
}

@test "a red run where the test is newer than its artifacts is not recorded" {
  touch -t 202001010000 "$T/sandbox/entrypoint.sh"
  touch -t 202101010000 "$T/tests/entry-test.bats"
  run bash_failed "node_modules/.bin/bats tests/entry-test.bats" "not ok 1 entrypoint runs scripts"
  assert_dir_not_exists "$T/agent-sessions"
}

@test "plain Bash *-test.sh runs are not test runs (tests are bats)" {
  printf '# Covers: sandbox/*\n' > "$T/tests/entry-test.sh"
  touch -t 202101010000 "$T/tests/entry-test.sh"
  artifact_newer_than_test
  run bash_failed "bash tests/entry-test.sh" "FAIL - something"
  assert_dir_not_exists "$T/agent-sessions"
}

@test "garbage input exits 0 and records nothing" {
  run record 'not json at all'
  assert_success
  assert_dir_not_exists "$T/agent-sessions"
}

# --- recorded: a failed green attempt ---

@test "a failed green attempt is recorded with test, artifact and first failing line" {
  artifact_newer_than_test
  run bash_failed "node_modules/.bin/bats tests/entry-test.bats" "1..3\nok 1 first thing\nnot ok 2 entrypoint runs scripts\nok 3 other"
  assert_success
  find_log
  assert_file_exists "$LOG"
  assert_equal "$(entries)" 1
  run failed_attempts
  assert_output --regexp '(^|'$'\n'')- [0-9]{4}-[0-9]{2}-[0-9]{2} [0-9]{2}:[0-9]{2}Z · implementation · tests/entry-test.bats → sandbox/entrypoint.sh · not ok 2 entrypoint runs scripts($|'$'\n'')'
}

@test "A7: a failed green test run writes a line in the session file's Failed attempts section, not in docs/failures.md" {
  local path
  path="$(bash "$T/scripts/session.sh" new)"
  artifact_newer_than_test
  bash_failed "node_modules/.bin/bats tests/entry-test.bats" "not ok 1 x"
  assert_equal "$LOG" "$T/$path"
  assert_equal "$(entries)" 1
  # The line is in that section, not in another one.
  run awk '/^## Learned$/ { on = 1; next } /^## / { on = 0 } on' "$LOG"
  refute_output --partial "implementation"
  # The hook filled the section in, so its placeholder is gone.
  run failed_attempts
  refute_output --partial "<!-- fill in"
  assert_file_not_exists "$T/docs/failures.md"
}

@test "A7: without a session file yet, the hook creates this session's file" {
  artifact_newer_than_test
  bash_failed "node_modules/.bin/bats tests/entry-test.bats" "not ok 1 x"
  [[ "$LOG" == "$T"/agent-sessions/*--feature--fh-1.md ]]
  assert_equal "$(entries)" 1
  assert_file_not_exists "$T/docs/failures.md"
}

@test "A7: the session id in the hook's input picks the session file" {
  artifact_newer_than_test
  CI_SANDBOX_SESSION_ID='' CLAUDE_CODE_SESSION_ID='' record '{"session_id":"from-hook","hook_event_name":"PostToolUseFailure","tool_name":"Bash","tool_input":{"command":"node_modules/.bin/bats tests/entry-test.bats"},"error":"not ok 1 x"}'
  run find "$T/agent-sessions" -name '*--from-hook.md'
  assert_output --partial "from-hook"
}

@test "passing lines are left out of the entry" {
  artifact_newer_than_test
  bash_failed "node_modules/.bin/bats tests/entry-test.bats" "ok 1 first thing\nnot ok 2 broken"
  run grep -F 'ok 1 first thing' "$LOG"
  assert_failure
  assert_equal "$(entries)" 1
}

@test "entries are appended, not overwritten" {
  artifact_newer_than_test
  bash_failed "node_modules/.bin/bats tests/entry-test.bats" "not ok 1 first"
  bash_failed "tests/run-all.sh tests/entry-test.bats" "not ok 1 second"
  assert_equal "$(entries)" 2
}

@test "a Windows path to the test is understood" {
  require_windows
  artifact_newer_than_test
  bash_failed "node_modules/.bin/bats $(win_path "$T/tests/entry-test.bats")" "not ok 1 again"
  assert_equal "$(entries)" 1
}

@test "long errors are truncated" {
  artifact_newer_than_test
  local long
  long="$(printf 'x%.0s' $(seq 1 2000))"
  bash_failed "node_modules/.bin/bats tests/entry-test.bats" "not ok 1 $long"
  local width
  width="$(failed_attempts | grep -E '^- [0-9]{4}-' | wc -c)"
  [ "$width" -lt 600 ]
}

# --- recorded by hand ---

@test "note records an abandoned attempt and names the requirement" {
  run note "hard requirement 3" "Tried iptables in the container; root can remove the rules, so abandoned"
  assert_success
  find_log
  run failed_attempts
  assert_output --partial '· hard requirement 3 · Tried iptables'
}

@test "secrets are redacted" {
  note "network" "curl -H 'Authorization: Bearer abc123secret' token=abc123secret password=hunter2"
  run grep -E 'abc123secret|hunter2' "$LOG"
  assert_failure
  assert_equal "$(entries)" 1
}

# --- recent ---

@test "recent shows the latest handoffs' failed attempts (it runs session.sh recent)" {
  note "req a" "first"
  note "req b" "second"
  run bash "$T/.claude/hooks/failure-hook.sh" recent
  assert_success
  assert_output --partial "req a"
  assert_output --partial "req b"
}

@test "recent with no session files says so" {
  run bash "$T/.claude/hooks/failure-hook.sh" recent
  assert_success
  assert_output --partial "no sessions yet"
}
