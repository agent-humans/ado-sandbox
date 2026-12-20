#!/usr/bin/env bash
# Records failed implementation attempts (decision 0021, scope; decision 0033,
# place) in the "## Failed attempts" section of the current session's file in
# agent-sessions/, found or created with scripts/session.sh.
#   failure-hook.sh record   reads PostToolUseFailure JSON on stdin. Writes a
#                            line only when a command that runs a bats test
#                            (tests/**/*-test.bats) fails AND an artifact it covers
#                            changed after the test did: a failed green
#                            attempt. Red runs and other failures are ignored.
#   failure-hook.sh note <requirement or test> <what was tried, why it failed>
#                            records an attempt by hand
#   failure-hook.sh recent   prints the latest handoffs and their failed
#                            attempts (scripts/session.sh recent)
# Never fails: a broken recorder must not get in the way of the work.
# conventions: no-errexit (a broken recorder must not get in the way)
set -u

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$ROOT" || exit 0
SESSION="$ROOT/scripts/session.sh"
input=""

shopt -s nocasematch   # Windows paths are case-insensitive

# Prints the JSON string value of a key with escapes undone (\n stays a
# newline), or nothing.
json_value() {
  local key="$1" raw
  raw="$(printf '%s' "$input" | grep -oE "\"$key\"[[:space:]]*:[[:space:]]*\"(\\\\.|[^\"\\\\])*\"" | head -n 1)" || true
  [[ -z "$raw" ]] && return 0
  raw="${raw#*:}"
  raw="${raw#"${raw%%\"*}"}"
  raw="${raw#\"}"
  raw="${raw%\"}"
  # Escaped backslashes first (via a placeholder), so "\\tests" in a Windows
  # path isn't read as a tab followed by "ests".
  printf '%s' "$raw" | sed -e 's/\\\\/\x01/g' -e 's/\\n/\n/g' -e 's/\\t/ /g' -e 's/\\"/"/g' -e 's/\x01/\\/g'
}

# One line, no secrets, at most $1 characters.
clean() {
  local max="$1"
  tr '\r\n\t`' '   '"'" \
    | sed -E \
      -e 's/(Authorization:[[:space:]]*(Bearer|Basic|Token)[[:space:]]+)[^[:space:]"'"'"']+/\1***/Ig' \
      -e 's/((token|password|passwd|pwd|secret|api[_-]?key|access[_-]?key|client[_-]?secret)=)[^[:space:]&"'"'"']+/\1***/Ig' \
      -e 's/  +/ /g' -e 's/^ //; s/ $//' \
    | cut -c1-"$max"
}

to_posix() {
  local p="${1//\\//}"
  if [[ "$p" =~ ^([A-Za-z]):/(.*)$ ]]; then
    p="/${BASH_REMATCH[1],,}/${BASH_REMATCH[2]}"
  fi
  printf '%s' "$p"
}
ROOT_A="$(to_posix "$ROOT")"
ROOT_B="$(to_posix "$(pwd -W 2>/dev/null || pwd)")"

# Path relative to the repository root, or nothing if outside it.
relative() {
  local p r
  p="$(to_posix "$1")"
  for r in "$ROOT_A" "$ROOT_B"; do
    if [[ "$p" == "$r"/* ]]; then
      printf '%s' "${p:${#r}+1}"
      return
    fi
  done
  [[ "$p" == /* ]] && return
  printf '%s' "${p#./}"
}

# The session id: the hook input's session_id wins, as it names the session
# that ran the command.
hook_session_id() {
  local id=""
  [[ -n "$input" ]] && id="$(json_value session_id)"
  printf '%s' "${id:-${CI_SANDBOX_SESSION_ID:-${CLAUDE_CODE_SESSION_ID:-}}}"
}

# The current session's file, created with session.sh new when it doesn't
# exist yet. Prints nothing when that fails.
session_file() {
  local id path
  id="$(hook_session_id)"
  [[ -f "$SESSION" ]] || return 0
  path="$(CI_SANDBOX_SESSION_ID="$id" bash "$SESSION" path 2>/dev/null)"
  if [[ -z "$path" ]]; then
    path="$(CI_SANDBOX_SESSION_ID="$id" bash "$SESSION" new 2>/dev/null)"
  fi
  [[ -n "$path" && -f "$ROOT/$path" ]] && printf '%s' "$ROOT/$path"
}

# append <line>: adds the line at the end of the "## Failed attempts"
# section, dropping the section's fill-in placeholder.
append() {
  local file
  file="$(session_file)"
  if [[ -z "$file" ]]; then
    echo "failure-hook: no session file to record in (scripts/session.sh missing or failing): $1" >&2
    return 0
  fi
  awk -v entry="$1" '
    {
      line = $0; sub(/\r$/, "", line)
      if (!done && line == "## Failed attempts") { print; print ""; in_section = 1; next }
      if (in_section && line ~ /^## /) {
        print entry; print ""; in_section = 0; done = 1; print; next
      }
      if (in_section && line ~ /^<!-- fill in/) next
      if (in_section && line == "") { if (content) blank++; next }
      if (in_section) { while (blank > 0) { print ""; blank-- } content = 1 }
      print
    }
    END {
      if (in_section) { print entry; done = 1 }
      if (!done) { print ""; print "## Failed attempts"; print ""; print entry }
    }
  ' "$file" > "$file.tmp" && mv "$file.tmp" "$file"
}

now() { date -u '+%Y-%m-%d %H:%MZ'; }

# Prints the artifacts covered by test file $1 that changed after it did.
changed_artifacts() {
  local test_file="$1" line pats=() pat f
  while IFS= read -r line; do
    line="${line%$'\r'}"
    line="${line#*Covers:}"
    read -r -a more <<< "$line"
    pats+=("${more[@]}")
  done < <(grep -hE '^[[:space:]]*(#|//)[[:space:]]*Covers:' "$test_file" 2>/dev/null)
  (( ${#pats[@]} )) || return 0
  while IFS= read -r f; do
    f="${f#./}"
    for pat in "${pats[@]}"; do
      # shellcheck disable=SC2053  # glob match on purpose
      if [[ "$f" == $pat && "$f" -nt "$test_file" ]]; then
        printf '%s\n' "$f"
        break
      fi
    done
  done < <(find . -type f -not -path './.git/*' -not -path './tests/*' | sort)
}

mode="${1:-}"
case "$mode" in
  record)
    input="$(cat)"
    [[ "$(json_value tool_name)" == "Bash" ]] || exit 0
    # shellcheck disable=SC1003  # '\\' is a literal backslash for tr, not an escaped quote
    cmd="$(json_value command | tr '\\' '/')"
    test_path="$(printf '%s' "$cmd" | grep -oE "[^ \"']*tests/[^ \"']*-test\.bats" | head -n 1)"
    [[ -z "$test_path" ]] && exit 0
    test_rel="$(relative "$test_path")"
    [[ -n "$test_rel" && -f "$test_rel" ]] || exit 0
    mapfile -t changed < <(changed_artifacts "$test_rel")
    (( ${#changed[@]} )) || exit 0      # red run: nothing changed since the test
    error="$(json_value error)"
    first="$(printf '%s\n' "$error" | grep -m 1 -E '(^|[[:space:]])(FAIL|not ok)([[:space:]]|$)')"
    [[ -z "$first" ]] && first="$(printf '%s\n' "$error" | grep -v -m 1 -E '^(Exit code|[[:space:]]*$)')"
    artifacts="$(IFS=,; printf '%s' "${changed[*]}" | sed 's/,/, /g' | clean 160)"
    append "- $(now) · implementation · $test_rel → $artifacts · $(printf '%s' "$first" | clean 300)"
    ;;
  note)
    what="$(printf '%s' "${2:-unspecified}" | clean 80)"
    message="$(printf '%s' "${3:-}" | clean 400)"
    append "- $(now) · $what · $message"
    ;;
  recent)
    [[ -f "$SESSION" ]] && bash "$SESSION" recent
    ;;
  *)
    echo "usage: failure-hook.sh record|note <requirement> <message>|recent" >&2
    ;;
esac
exit 0
