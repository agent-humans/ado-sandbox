#!/usr/bin/env bash
# Verifies that the enforcement is still switched on (decision 0023):
#   - .claude/settings.json is valid JSON and configures every required hook;
#   - tests/artifact-paths.txt still lists every required artifact pattern;
#   - the enforcement scripts exist, and package.json and pnpm-lock.yaml,
#     which pin the test runner (decision 0034).
#
# Usage:
#   scripts/check-guards.sh                 report; exit 0 (OK) or 1 (problems)
#   scripts/check-guards.sh --hook stop     Stop hook: exit 2 on problems, so
#                                           the agent fixes them; never twice
#   scripts/check-guards.sh --hook session  SessionStart hook: print a warning
#                                           into the new session; never blocks
# conventions: no-errexit (it collects every problem before reporting)
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT" || exit 1

SETTINGS=".claude/settings.json"
ARTIFACTS="tests/artifact-paths.txt"

# "<event key>|<text that must appear in the settings file>|<label>"
REQUIRED_HOOKS=(
  'PreToolUse|.claude/hooks/tests-hook.sh\" pre|tests-hook.sh pre (PreToolUse)'
  'PostToolUse|.claude/hooks/docs-hook.sh\" post|docs-hook.sh post (PostToolUse)'
  'Stop|.claude/hooks/docs-hook.sh\" stop|docs-hook.sh stop (Stop)'
  'Stop|.claude/hooks/tests-hook.sh\" stop|tests-hook.sh stop (Stop)'
  'Stop|scripts/check-guards.sh\" --hook stop|check-guards.sh --hook stop (Stop)'
  'Stop|scripts/check-lint.sh\" --hook stop|check-lint.sh --hook stop (Stop)'
  'Stop|.claude/hooks/context-hook.sh|context-hook.sh (Stop)'
  'PostToolUseFailure|.claude/hooks/failure-hook.sh\" record|failure-hook.sh record (PostToolUseFailure)'
  'SessionStart|scripts/session.sh\" recent|session.sh recent (SessionStart)'
  'Stop|scripts/session.sh\" check --hook stop|session.sh check --hook stop (Stop)'
  'SessionStart|scripts/check-guards.sh\" --hook session|check-guards.sh --hook session (SessionStart)'
  'PreToolUse|.claude/hooks/bash-hook.sh\" pre|bash-hook.sh pre (PreToolUse)'
  'Stop|scripts/check-conventions.sh\" --hook stop|check-conventions.sh --hook stop (Stop)'
)

REQUIRED_ARTIFACT_PATTERNS=(Dockerfile compose.yaml 'proxy/*' 'sandbox/*' 'bin/*' 'scripts/*' .claude/settings.json '.claude/hooks/*'
  package.json pnpm-lock.yaml biome.json '.github/workflows/*')

# The hook scripts live in .claude/hooks/ (decision 0027).
REQUIRED_FILES=(
  scripts/check-docs.sh scripts/check-tests.sh scripts/check-guards.sh scripts/check-red.sh
  .claude/hooks/docs-hook.sh .claude/hooks/tests-hook.sh .claude/hooks/failure-hook.sh
  .claude/hooks/context-hook.sh package.json pnpm-lock.yaml tests/run-all.sh tests/helpers/common.bash
  scripts/check-lint.sh
  scripts/check-conventions.sh .claude/hooks/bash-hook.sh .github/workflows/checks.yml
  scripts/session.sh scripts/gen-registries.sh
)

problems=()

if [[ ! -f "$SETTINGS" ]]; then
  problems+=("$SETTINGS is missing, so no hooks run")
else
  py="$(command -v python3 || command -v python || true)"
  if [[ -n "$py" ]] && ! "$py" -I -c 'import json,sys; json.load(open(sys.argv[1], encoding="utf-8"))' "$SETTINGS" 2>/dev/null; then
    problems+=("$SETTINGS is not valid JSON, so Claude Code ignores all of it")
  fi
  for entry in "${REQUIRED_HOOKS[@]}"; do
    IFS='|' read -r event text label <<< "$entry"
    if ! grep -qF "\"$event\"" "$SETTINGS" || ! grep -qF -- "$text" "$SETTINGS"; then
      problems+=("hook missing from $SETTINGS: $label")
    fi
  done
fi

if [[ ! -f "$ARTIFACTS" ]]; then
  problems+=("$ARTIFACTS is missing, so no artifact needs a test")
else
  for pat in "${REQUIRED_ARTIFACT_PATTERNS[@]}"; do
    grep -qxF -- "$pat" <(sed 's/\r$//' "$ARTIFACTS") || problems+=("artifact pattern missing from $ARTIFACTS: $pat")
  done
fi

for f in "${REQUIRED_FILES[@]}"; do
  [[ -e "$f" ]] || problems+=("enforcement file missing: $f")
done

mode="${1:-}"
case "$mode" in
  --hook)
    kind="${2:-}"
    input="$(cat)"
    (( ${#problems[@]} == 0 )) && exit 0
    if [[ "$kind" == "stop" ]]; then
      printf '%s' "$input" | grep -q '"stop_hook_active"[[:space:]]*:[[:space:]]*true' && exit 0
      printf 'FAIL: %s\n' "${problems[@]}" >&2
      echo "The enforcement is switched off or incomplete. Restore it before finishing (decision 0023); don't remove guards to get past a check." >&2
      exit 2
    fi
    echo "WARNING: the repository's enforcement is incomplete (decision 0023). Restore it before other work:"
    printf -- '- %s\n' "${problems[@]}"
    exit 0
    ;;
  *)
    if (( ${#problems[@]} > 0 )); then
      printf 'FAIL: %s\n' "${problems[@]}" >&2
      echo "check-guards: ${#problems[@]} problem(s) found." >&2
      exit 1
    fi
    echo "check-guards: OK"
    ;;
esac
exit 0
