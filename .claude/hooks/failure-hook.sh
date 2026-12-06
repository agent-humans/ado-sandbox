#!/usr/bin/env bash
# Records failed implementation attempts in docs/failures.md (decision 0021).
#   failure-hook.sh record   reads PostToolUseFailure JSON on stdin. Writes a
#                            line only when a command that runs a bats test
#                            (tests/**/*-test.bats) fails AND an artifact it covers
#                            changed after the test did: a failed green
#                            attempt. Red runs and other failures are ignored.
#   failure-hook.sh note <requirement or test> <what was tried, why it failed>
#                            records an attempt by hand
#   failure-hook.sh recent   prints the latest entries (SessionStart)
# Never fails: a broken recorder must not get in the way of the work.
# conventions: no-errexit (a broken recorder must not get in the way)
set -u

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$ROOT" || exit 0
LOG="$ROOT/docs/failures.md"
RECENT=15
ENTRY='^- [0-9]{4}-[0-9]{2}-[0-9]{2} '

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

ensure_log() {
  [[ -f "$LOG" ]] && return 0
  mkdir -p "$(dirname "$LOG")"
  cat > "$LOG" <<'EOF'
# Failures

The append-only log of **failed implementation attempts**: tries to meet a requirement that didn't work (decision 0021). It is not a log of every failed command.

1. **Automatic:** `.claude/hooks/failure-hook.sh` adds a line when a test run fails after an artifact the test covers has changed (a failed green attempt). Expected red runs aren't recorded.
2. **By hand:** when you abandon an approach, revert an attempt, or can't meet a requirement, run `bash .claude/hooks/failure-hook.sh note "<requirement or test>" "<what was tried and why it failed>"`.
3. When an entry teaches something, append an indented `- Lesson:` line under it. Never edit or delete lines, and never paste secrets.

Format: `- <UTC time> · implementation · <test> → <changed artifacts> · <first failing line>`, or `- <UTC time> · <requirement> · <what was tried>` for entries written by hand.

<!-- Append only. New lines go at the bottom; never edit or delete lines. -->

EOF
}

append() {
  ensure_log
  printf '%s\n' "$1" >> "$LOG"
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
    [[ -f "$LOG" ]] || exit 0
    total="$(grep -cE "$ENTRY" "$LOG" 2>/dev/null || true)"
    [[ "${total:-0}" == 0 ]] && exit 0
    shown=$(( total < RECENT ? total : RECENT ))
    echo "Recent failed implementation attempts (showing $shown of $total; full log: docs/failures.md). Check whether any affect your task:"
    grep -E "$ENTRY" "$LOG" | tail -n "$RECENT"
    ;;
  *)
    echo "usage: failure-hook.sh record|note <requirement> <message>|recent" >&2
    ;;
esac
exit 0
