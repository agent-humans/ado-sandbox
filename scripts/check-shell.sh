#!/usr/bin/env bash
# Runs ShellCheck on every shell file git tracks: *.sh, *.bash and *.bats
# (AGENTS.md conventions; decision 0035). ShellCheck is installed on the host,
# version 0.10 or later; never through npm.
#
# Usage:
#   scripts/check-shell.sh    exit 0 (OK) or 1 (findings, or ShellCheck
#                             missing or too old)
# SHELLCHECK overrides the ShellCheck binary (default: shellcheck on PATH).
# conventions: no-errexit (it reports ShellCheck's findings instead of stopping)
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT" || exit 1

SHELLCHECK="${SHELLCHECK:-shellcheck}"
MIN_MAJOR=0
MIN_MINOR=10
INSTALL="Install it on the host: brew install shellcheck (macOS), winget install koalaman.shellcheck or scoop install shellcheck (Windows), apt install shellcheck (Linux)"

if ! command -v "$SHELLCHECK" >/dev/null 2>&1; then
  echo "check-shell: ShellCheck isn't installed (decision 0035). $INSTALL" >&2
  exit 1
fi

version="$("$SHELLCHECK" --version 2>/dev/null | sed -n 's/^version: *//p' | head -n 1)"
IFS=. read -r major minor _ <<< "$version"
if [[ ! "$major" =~ ^[0-9]+$ || ! "$minor" =~ ^[0-9]+$ ]] ||
  (( major < MIN_MAJOR || (major == MIN_MAJOR && minor < MIN_MINOR) )); then
  echo "check-shell: ShellCheck ${version:-of unknown version} is older than $MIN_MAJOR.$MIN_MINOR (decision 0035). $INSTALL" >&2
  exit 1
fi

mapfile -d '' files < <(git ls-files -z -- '*.sh' '*.bash' '*.bats')
if (( ${#files[@]} == 0 )); then
  echo "check-shell: OK (no shell files tracked)"
  exit 0
fi

if output="$("$SHELLCHECK" -x "${files[@]}" 2>&1)"; then
  echo "check-shell: OK (${#files[@]} files, ShellCheck $version)"
  exit 0
fi
printf '%s\n' "$output" >&2
echo "check-shell: ShellCheck found problems. Fix them in the code; disable a rule only for an intended pattern, with a reason (decision 0035)." >&2
exit 1
