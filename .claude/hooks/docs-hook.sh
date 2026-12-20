#!/usr/bin/env bash
# Claude Code hook that runs scripts/check-docs.sh.
#   docs-hook.sh post   PostToolUse on Edit|Write: checks after a .md file changes
#   docs-hook.sh stop   Stop: the same check, before the agent finishes (the
#                       session handoff is checked by scripts/session.sh check,
#                       a Stop hook of its own: decision 0033)
# Exit 2 sends the failures back to the agent so it fixes them.
# conventions: no-errexit (it collects the checker's failures and reports them)
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
mode="${1:-}"
input="$(cat)"


case "$mode" in
  post)
    file="$(printf '%s' "$input" | grep -o '"file_path"[[:space:]]*:[[:space:]]*"[^"]*"' | head -n 1 | sed 's/.*"\([^"]*\)"$/\1/')"
    case "$file" in
      *.md) ;;
      *) exit 0 ;;
    esac
    if ! out="$(bash "$ROOT/scripts/check-docs.sh" 2>&1)"; then
      printf '%s\n' "$out" >&2
      echo "Docs check failed after editing $file. Fix these before you finish (see .claude/skills/update-docs/SKILL.md)." >&2
      exit 2
    fi
    ;;
  stop)
    # Don't block a second time in a row, so the agent can't get stuck.
    if printf '%s' "$input" | grep -q '"stop_hook_active"[[:space:]]*:[[:space:]]*true'; then
      exit 0
    fi
    if ! out="$(bash "$ROOT/scripts/check-docs.sh" 2>&1)"; then
      printf '%s\n' "$out" >&2
      echo "Docs are out of sync. Fix these before finishing (see .claude/skills/update-docs/SKILL.md)." >&2
      exit 2
    fi
    ;;
  *)
    echo "usage: docs-hook.sh post|stop" >&2
    exit 1
    ;;
esac
exit 0
