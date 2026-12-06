#!/usr/bin/env bash
# Claude Code hook that runs scripts/check-tests.sh (decision 0017).
#   tests-hook.sh pre    PreToolUse on Edit|Write: blocks writing an artifact
#                        that no test covers
#   tests-hook.sh stop   Stop: blocks finishing while any artifact in the
#                        repository is uncovered (catches files written by
#                        other means, such as shell commands)
# Exit 2 blocks the action and sends the reason back to the agent.
# conventions: no-errexit (a crashing checker must warn, not block every write)
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
mode="${1:-}"
input="$(cat)"


case "$mode" in
  pre)
    file="$(printf '%s' "$input" | grep -o '"file_path"[[:space:]]*:[[:space:]]*"[^"]*"' | head -n 1 | sed 's/.*"\([^"]*\)"$/\1/')"
    [[ -z "$file" ]] && exit 0
    file="${file//\\\\/\\}"   # undo JSON escaping of backslashes
    code=0
    out="$(bash "$ROOT/scripts/check-tests.sh" "$file" 2>&1)" || code=$?
    if (( code == 1 )); then
      printf '%s\n' "$out" >&2
      echo "Blocked: write the covering test first (test-first skill)." >&2
      exit 2
    elif (( code != 0 )); then
      # The checker crashed. Let the write through so it can be repaired;
      # the Stop hook still blocks until it works again.
      printf '%s\n' "$out" >&2
      echo "Warning: scripts/check-tests.sh is broken (exit $code), so this write was not checked. Repair it; the Stop hook blocks until it works." >&2
      exit 0
    fi
    ;;
  stop)
    if printf '%s' "$input" | grep -q '"stop_hook_active"[[:space:]]*:[[:space:]]*true'; then
      exit 0
    fi
    code=0
    out="$(bash "$ROOT/scripts/check-tests.sh" --all 2>&1)" || code=$?
    if (( code == 1 )); then
      printf '%s\n' "$out" >&2
      echo "Artifacts without tests exist. Add covering tests (test-first skill) before finishing." >&2
      exit 2
    elif (( code != 0 )); then
      printf '%s\n' "$out" >&2
      echo "scripts/check-tests.sh is broken (exit $code). Repair it before finishing: test presence is not being enforced." >&2
      exit 2
    fi
    ;;
  *)
    echo "usage: tests-hook.sh pre|stop" >&2
    exit 1
    ;;
esac
exit 0
