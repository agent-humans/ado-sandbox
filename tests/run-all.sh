#!/usr/bin/env bash
# Runs every tests/**/*-test.bats with bats-core from node_modules (decisions
# 0019, 0034). Install it first: pnpm install --frozen-lockfile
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

BATS="$ROOT/node_modules/.bin/bats"
if [[ ! -x "$BATS" ]]; then
  echo "run-all: bats isn't installed. Run: pnpm install --frozen-lockfile (decision 0034)" >&2
  exit 1
fi

exec "$BATS" "${args[@]}" "$@" "${files[@]}"
