#!/usr/bin/env bash
# Reports which tools ci-sandbox needs are available (decision 0024), so a new
# session doesn't have to rediscover the environment.
#   scripts/doctor.sh              one line per tool: ok|missing <tool> <details>
#   scripts/doctor.sh --markdown   a table for docs/progress.md
# Only reports: never fails, never installs anything.
# conventions: no-errexit (missing tools are reported, not fatal)
set -u

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
rows=()
add() { rows+=("$1|$2|$3"); }   # status|tool|details

first_line() { "$@" 2>/dev/null | head -n 1; }

check() { # <tool> <command> <version args...>
  local tool="$1" cmd="$2"
  shift 2
  if command -v "$cmd" >/dev/null 2>&1; then
    add ok "$tool" "$(first_line "$cmd" "$@")"
  else
    add missing "$tool" "not on PATH"
  fi
}

check bash bash --version
check git git --version

if command -v docker >/dev/null 2>&1; then
  daemon="daemon running"
  docker info >/dev/null 2>&1 || daemon="daemon NOT running"
  add ok docker "$(first_line docker --version) ($daemon)"
  if docker compose version >/dev/null 2>&1; then
    add ok "docker compose" "$(first_line docker compose version)"
  else
    add missing "docker compose" "plugin not available"
  fi
else
  add missing docker "not on PATH"
  add missing "docker compose" "needs docker"
fi

# python3 or python, skipping stubs that exist but don't run (Windows Store).
py=""
for c in python3 python; do
  if command -v "$c" >/dev/null 2>&1 && "$c" -c 'import sys' >/dev/null 2>&1; then py="$c"; break; fi
done
if [[ -n "$py" ]]; then
  add ok python3 "$(first_line "$py" --version) ($py)"
  if v="$("$py" -c 'import yaml; print(yaml.__version__)' 2>/dev/null)"; then
    add ok pyyaml "$v"
  else
    add missing pyyaml "not importable by $py"
  fi
else
  add missing python3 "not on PATH"
  add missing pyyaml "needs python3"
fi

check shellcheck shellcheck --version

# bats comes from node_modules (decision 0034).
bats="$ROOT/node_modules/.bin/bats"
if [[ -x "$bats" ]]; then
  add ok bats "$(first_line "$bats" --version) (node_modules)"
else
  add missing bats "not installed; run pnpm install --frozen-lockfile"
fi

# pnpm manages the development tools (decision 0029); Biome lints (0030).
check node node --version
check pnpm pnpm --version
biome="$ROOT/node_modules/.bin/biome"
if [[ -x "$biome" ]]; then
  add ok biome "$(first_line "$biome" --version) (node_modules)"
else
  add missing biome "not installed; run pnpm install --frozen-lockfile"
fi

if command -v cygpath >/dev/null 2>&1; then
  add note windows "Git Bash on Windows (cygpath found); watch for path conversion"
fi

if [[ "${1:-}" == "--markdown" ]]; then
  echo "| Tool | Status | Details |"
  echo "| --- | --- | --- |"
  for r in "${rows[@]}"; do
    IFS='|' read -r status tool details <<< "$r"
    echo "| $tool | $status | ${details//|//} |"
  done
else
  for r in "${rows[@]}"; do
    IFS='|' read -r status tool details <<< "$r"
    printf '%-8s %-15s %s\n' "$status" "$tool" "$details"
  done
fi
exit 0
