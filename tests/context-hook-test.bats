#!/usr/bin/env bats
# Requirement: decision 0022. When a turn ends, show how much of the context
# window the conversation uses and how much is left, estimated from the last
# main-thread assistant message's token usage in the transcript. Never blocks.
# Covers: .claude/hooks/context-hook.sh

setup() {
  load helpers/common
  T="$(make_repo .claude/hooks/context-hook.sh)"
  TR="$T/transcript.jsonl"
  {
    printf '{"type":"user","message":{"role":"user","content":"hi"}}\n'
    usage_line claude-sonnet-4-5 10 1000 500 100
    usage_line claude-sonnet-4-5 2000 90000 8000 3000   # last main-thread usage: 103000
    usage_line claude-haiku-5-5 5 5 5 5 true             # subagent: ignored
    printf '{"type":"user","message":{"role":"user","content":"thanks"}}\n'
  } > "$TR"
}

# usage_line <model> <input> <cache_read> <cache_create> <output> [sidechain]
usage_line() {
  printf '{"type":"assistant","isSidechain":%s,"message":{"model":"%s","role":"assistant","usage":{"input_tokens":%s,"cache_creation_input_tokens":%s,"cache_read_input_tokens":%s,"cache_creation":{"ephemeral_5m_input_tokens":999999},"output_tokens":%s}}}\n' \
    "${6:-false}" "$1" "$2" "$4" "$3" "$5"
}
hook() { # <transcript path> [window override]
  printf '{"session_id":"s","transcript_path":"%s","stop_hook_active":false}' "${1//\\/\\\\}" \
    | env ${2:+CI_SANDBOX_CONTEXT_WINDOW=$2} bash "$T/.claude/hooks/context-hook.sh"
}

@test "shows used, window, percentage and left as a systemMessage" {
  run hook "$TR"
  assert_success
  assert_output '{"systemMessage":"Context: 103.0k of 200.0k used (52%), 97.0k left (estimate)"}'
}

@test "uses the last main-thread message, ignoring subagents and nested cache counters" {
  run hook "$TR"
  assert_output --partial "103.0k of"
}

@test "Claude 5 models default to a 1M window" {
  # Found on real transcripts: claude-opus-5-5 sessions exceed 400k tokens.
  usage_line claude-opus-5-5 0 427000 0 0 >> "$TR"
  run hook "$TR"
  assert_output --partial "427.0k of 1000.0k used (43%), 573.0k left"
}

@test "[1m] models use a 1M window" {
  usage_line 'claude-opus-4-1[1m]' 0 250000 0 0 >> "$TR"
  run hook "$TR"
  assert_output --partial "250.0k of 1000.0k used (25%), 750.0k left"
}

@test "CI_SANDBOX_CONTEXT_WINDOW overrides the window" {
  run hook "$TR" 500000
  assert_output --partial "103.0k of 500.0k used"
}

@test "usage above the assumed window says the window is unknown, never over 100%" {
  usage_line claude-sonnet-4-5 0 250000 0 0 >> "$TR"
  run hook "$TR"
  assert_success
  assert_output --partial "250.0k used"
  assert_output --partial "window unknown"
  refute_output --regexp '[0-9]{3,}%'
}

@test "a Windows transcript path works" {
  require_windows
  run hook "$(win_path "$TR")"
  assert_output --partial "103.0k of 200.0k"
}

@test "a missing transcript prints nothing and exits 0" {
  run hook "$T/nope.jsonl"
  assert_success
  assert_output ""
}

@test "a transcript without usage prints nothing and exits 0" {
  printf '{"type":"user"}\n' > "$T/empty.jsonl"
  run hook "$T/empty.jsonl"
  assert_success
  assert_output ""
}

@test "garbage input exits 0" {
  run bash -c "echo 'not json' | bash '$T/.claude/hooks/context-hook.sh'"
  assert_success
}
