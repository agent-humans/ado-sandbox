#!/usr/bin/env bash
# Tests for scripts/hooks/context-hook.sh.
# Requirement: decision 0022. When a turn ends, show how much of the context
# window the conversation uses and how much is left, estimated from the last
# main-thread assistant message's token usage in the transcript. Never blocks.
# Plain Bash during the bats-core transition (decision 0019); port to
# tests/context-hook-test.bats when vendor/bats/ exists.
# Covers: scripts/hooks/context-hook.sh
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/.." && pwd)"
# shellcheck source=tests/lib/assert.sh
source "$HERE/lib/assert.sh"

T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
mkdir -p "$T/scripts/hooks"
cp "$REPO/scripts/hooks/context-hook.sh" "$T/scripts/hooks/" 2>/dev/null
HOOK="$T/scripts/hooks/context-hook.sh"

usage_line() { # <model> <input> <cache_read> <cache_create> <output> [sidechain]
  printf '{"type":"assistant","isSidechain":%s,"message":{"model":"%s","role":"assistant","usage":{"input_tokens":%s,"cache_creation_input_tokens":%s,"cache_read_input_tokens":%s,"cache_creation":{"ephemeral_5m_input_tokens":999999},"output_tokens":%s}}}\n' \
    "${6:-false}" "$1" "$2" "$4" "$3" "$5"
}
stop_input() { printf '{"session_id":"s","transcript_path":"%s","stop_hook_active":false}' "${1//\\/\\\\}"; }
run_hook() { stop_input "$1" | env ${2:+CI_SANDBOX_CONTEXT_WINDOW=$2} bash "$HOOK"; }

TR="$T/transcript.jsonl"
{
  printf '{"type":"user","message":{"role":"user","content":"hi"}}\n'
  usage_line claude-sonnet-4-5 10 1000 500 100
  usage_line claude-sonnet-4-5 2000 90000 8000 3000        # last main-thread usage: 103000
  usage_line claude-haiku-5-5 5 5 5 5 true                  # subagent: ignored
  printf '{"type":"user","message":{"role":"user","content":"thanks"}}\n'
} > "$TR"

echo "# reporting"
assert_exit 0 "exits 0" -- run_hook "$TR"
assert_output_contains '"systemMessage"' "prints a systemMessage for the user"
assert_output_contains "103.0k" "sums the last main-thread message's tokens (ignores subagents and nested cache counters)"
assert_output_contains "200.0k" "older models default to a 200k window"
assert_output_contains "52%" "shows the percentage used"
assert_output_contains "97.0k left" "shows what is left"

# Found on real transcripts: claude-opus-5-5 sessions exceed 400k tokens,
# so Claude 5 models can't be assumed to have 200k.
usage_line claude-opus-5-5 0 427000 0 0 >> "$TR"
assert_exit 0 "Claude 5 models are recognized" -- run_hook "$TR"
assert_output_contains "427.0k of 1000.0k" "Claude 5 models default to a 1M window"
assert_output_contains "573.0k left" "left is computed against the 1M window"

usage_line claude-sonnet-4-5 0 250000 0 0 >> "$TR"
assert_exit 0 "usage above the assumed window exits 0" -- run_hook "$TR"
assert_output_contains "250.0k used" "usage above the window still reports what is used"
assert_output_contains "window unknown" "usage above the window says the window is unknown"
over_100_pct() { printf '%s' "$1" | grep -qE '[0-9]{3,}%'; }
assert_exit 1 "usage above the window never shows a percentage over 100" -- over_100_pct "$_last_output"

usage_line 'claude-opus-4-1[1m]' 0 250000 0 0 >> "$TR"
assert_exit 0 "1M-context models are recognized" -- run_hook "$TR"
assert_output_contains "1000.0k" "a [1m] model uses a 1M window"
assert_output_contains "750.0k left" "left is computed against the 1M window"

assert_exit 0 "the window can be overridden" -- run_hook "$TR" 500000
assert_output_contains "500.0k" "override sets the window"

if command -v cygpath >/dev/null 2>&1; then
  assert_exit 0 "a Windows transcript path works" -- run_hook "$(cygpath -w "$TR")"
  assert_output_contains "250.0k" "Windows path reads the same transcript"
fi

echo "# quiet and safe"
assert_exit 0 "missing transcript exits 0" -- run_hook "$T/nope.jsonl"
assert_exit 0 "missing transcript prints nothing" -- test -z "$_last_output"
printf '{"type":"user"}\n' > "$T/empty.jsonl"
assert_exit 0 "transcript without usage exits 0" -- run_hook "$T/empty.jsonl"
assert_exit 0 "transcript without usage prints nothing" -- test -z "$_last_output"
assert_exit 0 "garbage input exits 0" -- bash -c "echo 'not json' | bash '$HOOK'"

finish
