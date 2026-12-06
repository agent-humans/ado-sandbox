#!/usr/bin/env bash
# Claude Code Stop hook (decision 0022): shows how much of the context window
# the conversation uses and how much is left.
#
# Estimate: the token usage of the last main-thread assistant message in the
# transcript (input + cache read + cache creation + output) against the
# model's window. The window is 1M for models whose ID ends in "[1m]",
# otherwise 200k. Set CI_SANDBOX_CONTEXT_WINDOW to override it.
# Never blocks and never fails: prints a systemMessage, or nothing.
# conventions: no-errexit (a report-only hook must never crash)
set -u

input="$(cat)"

path="$(printf '%s' "$input" | grep -oE '"transcript_path"[[:space:]]*:[[:space:]]*"(\\.|[^"\\])*"' | head -n 1 \
  | sed -E 's/^"transcript_path"[[:space:]]*:[[:space:]]*"//; s/"$//')"
[[ -z "$path" ]] && exit 0
path="${path//\\\\/\\}"                      # undo JSON escaping
if [[ "$path" =~ ^([A-Za-z]):[\\/](.*)$ ]]; then   # C:\x or C:/x -> /c/x
  rest="${BASH_REMATCH[2]}"
  path="/${BASH_REMATCH[1],,}/${rest//\\//}"
fi
[[ -f "$path" ]] || exit 0

line="$(grep '"type":"assistant"' "$path" 2>/dev/null | grep '"usage"' | grep -v '"isSidechain":true' | tail -n 1)"
[[ -z "$line" ]] && exit 0

num() {
  local v
  v="$(printf '%s' "$line" | grep -oE "\"$1\":[0-9]+" | head -n 1 | cut -d: -f2)"
  printf '%s' "${v:-0}"
}
used=$(( $(num input_tokens) + $(num cache_read_input_tokens) + $(num cache_creation_input_tokens) + $(num output_tokens) ))

model="$(printf '%s' "$line" | grep -oE '"model":"[^"]*"' | head -n 1 | cut -d'"' -f4)"
window="${CI_SANDBOX_CONTEXT_WINDOW:-}"
if [[ ! "$window" =~ ^[0-9]+$ || "$window" == 0 ]]; then
  if [[ "$model" == *"[1m]"* || "$model" =~ ^claude-[a-z]+-5(-|$) ]]; then
    window=1000000   # Claude 5 models: seen past 400k tokens in real sessions
  else
    window=200000
  fi
fi

k() { awk -v n="$1" 'BEGIN { printf "%.1fk", n / 1000 }'; }

if (( used > window )); then
  printf '{"systemMessage":"Context: %s used; window unknown for %s (above the assumed %s). Set CI_SANDBOX_CONTEXT_WINDOW."}\n' \
    "$(k "$used")" "${model:-this model}" "$(k "$window")"
  exit 0
fi

left=$(( window - used ))
pct=$(( (used * 100 + window / 2) / window ))
printf '{"systemMessage":"Context: %s of %s used (%s%%), %s left (estimate)"}\n' \
  "$(k "$used")" "$(k "$window")" "$pct" "$(k "$left")"
exit 0
