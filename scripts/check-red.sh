#!/usr/bin/env bash
# Proves that tests can fail (decision 0023). For each bats test, copies the
# repository to a throwaway folder, deletes the artifacts the test covers
# (its "# Covers:" globs), runs the test there, and expects it to FAIL.
# A test that still passes without its artifacts is vacuous.
#
# Usage:
#   scripts/check-red.sh tests/<name>-test.bats...
#   scripts/check-red.sh --all
# Exit code: 0 when every test checked is red without its artifacts (or has no
# artifacts yet), 1 otherwise. The repository itself is never modified.
# conventions: no-errexit (failing test runs are the expected result)
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT" || exit 1
BATS="$ROOT/node_modules/.bin/bats"
# Without bats every test would "fail", so every test would look red
# (decision 0034). Refuse instead.
if [[ ! -x "$BATS" ]]; then
  echo "check-red: bats isn't installed. Run: pnpm install --frozen-lockfile (decision 0034)" >&2
  exit 1
fi

covered_artifacts() {
  local test="$1" line pats=() more f p
  while IFS= read -r line; do
    line="${line%$'\r'}"
    line="${line#*Covers:}"
    read -r -a more <<< "$line"
    pats+=("${more[@]}")
  done < <(grep -hE '^[[:space:]]*#[[:space:]]*Covers:' "$test")
  (( ${#pats[@]} )) || return 0
  while IFS= read -r f; do
    f="${f#./}"
    for p in "${pats[@]}"; do
      # shellcheck disable=SC2053  # glob match on purpose
      if [[ "$f" == $p ]]; then printf '%s\n' "$f"; break; fi
    done
  done < <(find . -type f -not -path './.git/*' -not -path './tests/*' -not -path './node_modules/*' | sort)
}

check_one() {
  local test="${1#./}" copy a rc=0
  if [[ "$test" != tests/*-test.bats || ! -f "$test" ]]; then
    echo "FAIL: $test is not a tests/**/<name>-test.bats file" >&2
    return 1
  fi
  mapfile -t arts < <(covered_artifacts "$test")
  if (( ${#arts[@]} == 0 )); then
    echo "skip    $test: none of the artifacts it covers exist yet"
    return 0
  fi
  copy="$(mktemp -d)"
  # The copy shares the installed packages instead of copying them.
  tar -c --exclude=./.git --exclude=./node_modules -f - . | tar -x -f - -C "$copy"
  ln -s "$ROOT/node_modules" "$copy/node_modules"
  for a in "${arts[@]}"; do rm -f "$copy/$a"; done
  if (cd "$copy" && "$BATS" "$test" >/dev/null 2>&1); then
    echo "FAIL: $test still passes without its artifacts (${arts[*]}): it can't fail, so it proves nothing" >&2
    rc=1
  else
    echo "red OK  $test (fails without ${arts[*]})"
  fi
  rm -rf "$copy"
  return "$rc"
}

if [[ "${1:-}" == "--all" ]]; then
  mapfile -t tests < <(find tests -type f -name '*-test.bats' -not -path 'tests/fixtures/*' | sort)
else
  tests=("$@")
fi
(( ${#tests[@]} )) || { echo "usage: check-red.sh tests/<name>-test.bats... | --all" >&2; exit 1; }

status=0
for t in "${tests[@]}"; do
  check_one "$t" || status=1
done
exit "$status"
