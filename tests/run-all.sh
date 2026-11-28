#!/usr/bin/env bash
# Runs every tests/**/*-test.bats with the vendored bats-core (decision 0019).
#   tests/run-all.sh            all tests
#   tests/run-all.sh --fast     skips tests tagged docker
#   tests/run-all.sh [--fast] [bats options...]
# Run it directly, not piped into grep or tail, so failures reach the
# failure-recording hook (decision 0021).
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

args=()
if [[ "${1:-}" == "--fast" ]]; then
  args+=(--filter-tags '!docker')
  shift
fi

mapfile -t files < <(find tests -type f -name '*-test.bats' -not -path 'tests/fixtures/*' | sort)
if (( ${#files[@]} == 0 )); then
  echo "run-all: no tests/**/*-test.bats files found" >&2
  exit 1
fi

exec "$ROOT/vendor/bats/bats-core/bin/bats" "${args[@]}" "$@" "${files[@]}"
