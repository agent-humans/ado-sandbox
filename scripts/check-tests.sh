#!/usr/bin/env bash
# Enforces "test first" (decision 0016): an artifact may only exist or be
# written when a test declares that it covers it.
#
# Usage:
#   scripts/check-tests.sh <path>...   check the given paths (relative,
#                                      absolute, or Windows-style)
#   scripts/check-tests.sh --all       check every artifact in the repository
#
# Artifacts are the paths matched by tests/artifact-paths.txt. A test covers a
# path when a file under tests/ named <name>-test.sh or <name>-test.py (outside
# tests/fixtures/) has a line "# Covers: <glob> [<glob>...]" that matches it.
# Exit code: 0 when every artifact checked is covered, 1 otherwise.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
ARTIFACTS="tests/artifact-paths.txt"

# Windows paths are case-insensitive.
shopt -s nocasematch

# Converts C:\x\y or C:/x/y to /c/x/y; leaves POSIX paths alone.
to_posix() {
  local p="${1//\\//}"
  if [[ "$p" =~ ^([A-Za-z]):/(.*)$ ]]; then
    p="/${BASH_REMATCH[1],,}/${BASH_REMATCH[2]}"
  fi
  printf '%s' "$p"
}

# The repository root in both spellings Git Bash can produce.
ROOT_A="$(to_posix "$ROOT")"
ROOT_B="$(to_posix "$(pwd -W 2>/dev/null || pwd)")"

# Prints the path relative to the repository root, or nothing if it is
# outside the repository.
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

artifact_patterns=()
if [[ -f "$ARTIFACTS" ]]; then
  while IFS= read -r line || [[ -n "$line" ]]; do
    line="${line%$'\r'}"
    [[ -z "${line// }" || "$line" == \#* ]] && continue
    artifact_patterns+=("$line")
  done < "$ARTIFACTS"
fi

cover_patterns=()
if [[ -d tests ]]; then
  while IFS= read -r line; do
    line="${line%$'\r'}"
    line="${line#*Covers:}"
    # Split on spaces without glob expansion, so "sandbox/*" stays a pattern.
    read -r -a pats <<< "$line"
    cover_patterns+=("${pats[@]}")
  done < <(find tests -type f \( -name '*-test.sh' -o -name '*-test.py' \) -not -path 'tests/fixtures/*' -exec grep -hE '^[[:space:]]*(#|//)[[:space:]]*Covers:' {} + 2>/dev/null || true)
fi

is_artifact() {
  local pat
  for pat in "${artifact_patterns[@]}"; do
    # shellcheck disable=SC2053  # unquoted on purpose: glob match
    [[ "$1" == $pat ]] && return 0
  done
  return 1
}

is_covered() {
  local pat
  for pat in "${cover_patterns[@]}"; do
    # shellcheck disable=SC2053
    [[ "$1" == $pat ]] && return 0
  done
  return 1
}

missing=()
check_path() {
  local rel="$1"
  [[ -z "$rel" ]] && return 0
  is_artifact "$rel" || return 0
  is_covered "$rel" || missing+=("$rel")
}

if [[ "${1:-}" == "--all" ]]; then
  while IFS= read -r f; do
    check_path "${f#./}"
  done < <(find . -type f -not -path './.git/*' | sort)
else
  for arg in "$@"; do
    check_path "$(relative "$arg")"
  done
fi

if (( ${#missing[@]} > 0 )); then
  for rel in "${missing[@]}"; do
    echo "FAIL: $rel is an artifact (see $ARTIFACTS) but no test covers it." >&2
  done
  cat >&2 <<'EOF'
Write the test first: add or extend a test under tests/ (named <name>-test.sh or <name>-test.py),
add a line "# Covers: <path or glob>" for the artifact, run it and see it fail,
and only then write the artifact. See .claude/skills/test-first/SKILL.md.
EOF
  exit 1
fi
exit 0
