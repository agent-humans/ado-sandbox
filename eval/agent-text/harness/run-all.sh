#!/usr/bin/env bash
# Runs all 18 replicates (2 tasks x 3 conditions x 3), shuffled with the
# pre-registered seed, up to EVAL_PARALLEL at a time (default 3; the
# pre-registration said 6, lowered after the usage limit stopped a batch:
# a recorded deviation, see scorecard.md).
# Usage: run-all.sh <conditions.git> <runs-dir>
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
conditions="$1" runs="$2"
mkdir -p "$runs"

python3 -I -c '
import random
runs = [(t, c, r) for t in ("precommit", "allowlist") for c in "ABC" for r in (1, 2, 3)]
random.Random(20261205).shuffle(runs)
for t, c, r in runs:
    print(t, c, r)
' > "$runs/order.txt"

export EVAL_HERE="$HERE" EVAL_CONDITIONS="$conditions" EVAL_RUNS="$runs"
# shellcheck disable=SC2016 # expanded by the inner bash, from the environment
awk '{print $2, $1, $3}' "$runs/order.txt" |
  xargs -n 3 -P "${EVAL_PARALLEL:-3}" bash -c 'bash "$EVAL_HERE/run-replicate.sh" "$EVAL_CONDITIONS" "$1" "$2" "$3" "$EVAL_RUNS"' _
