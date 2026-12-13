#!/usr/bin/env bash
# Lints and format-checks every file type Biome supports (decision 0030),
# with the settings in biome.json. Never changes files; to apply fixes, run
#   pnpm exec biome check --write .
#
# Usage:
#   scripts/check-lint.sh              report; exit 0 (OK) or 1 (problems)
#   scripts/check-lint.sh --hook stop  Stop hook: exit 2 on problems, so the
#                                      agent fixes them; never twice in a row
# conventions: no-errexit (it reports Biome's failures instead of stopping)
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT" || exit 1

BIOME="$ROOT/node_modules/.bin/biome"

run_check() {
  if [[ ! -x "$BIOME" ]]; then
    echo "check-lint: Biome isn't installed. Run: pnpm install --frozen-lockfile (decision 0029)"
    return 1
  fi
  "$BIOME" check --colors=off . 2>&1
}

if [[ "${1:-}" == "--hook" ]]; then
  input="$(cat)"
  output="$(run_check)" && exit 0
  printf '%s' "$input" | grep -q '"stop_hook_active"[[:space:]]*:[[:space:]]*true' && exit 0
  printf '%s\n' "$output" >&2
  echo "Biome found problems (decision 0030). Fix them, for example with: pnpm exec biome check --write ." >&2
  exit 2
fi

if output="$(run_check)"; then
  echo "check-lint: OK"
  exit 0
fi
printf '%s\n' "$output" >&2
echo "check-lint: problems found. Fix them, for example with: pnpm exec biome check --write ." >&2
exit 1
