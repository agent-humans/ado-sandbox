#!/usr/bin/env bash
# Runs one replicate: a fresh clone of one condition, one headless agent run,
# nothing shared with any other run (preregistration.md, "Runs").
#
# Usage: run-replicate.sh <conditions.git> <condition A|B|C> <task> <rep> <runs-dir>
#   <task> is a file name in eval/agent-text/tasks/ without .txt.
# Leaves <runs-dir>/<run-id>/ with repo/ (the finished clone), transcript.jsonl,
# base (the condition commit) and exit (the agent's exit code).
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
conditions="$1" cond="$2" task="$3" rep="$4" runs="$5"
MODEL="${EVAL_MODEL:-claude-sonnet-5-5}"
TIMEOUT_SECONDS="${EVAL_TIMEOUT:-2700}"

id="$task-$cond-$rep"
dir="$runs/$id"
rm -rf "$dir"
mkdir -p "$dir"
dir="$(cd "$dir" && pwd)"

# A fresh clone on a neutral branch name, with no remote, so the run can't
# push anywhere and the branch name doesn't reveal the condition.
git clone -q -b "$cond" "$conditions" "$dir/repo"
git -C "$dir/repo" checkout -q -b work
git -C "$dir/repo" branch -q -D "$cond"
git -C "$dir/repo" remote remove origin
git -C "$dir/repo" config user.name "Eval Agent"
git -C "$dir/repo" config user.email "agent@example.invalid"
git -C "$dir/repo" rev-parse HEAD > "$dir/base"
# Test dependencies from the local pnpm store, as a developer would have them.
(cd "$dir/repo" && pnpm install --frozen-lockfile --offline > "$dir/setup.log" 2>&1)

prompt="$(cat "$HERE/tasks/$task.txt")"
# A clean environment: only what the CLI needs to start and authenticate.
# User-level settings (hooks, plugins) and MCP servers are excluded; the
# project's own hooks run, as they do for every agent in this repository.
(
  cd "$dir/repo"
  env -i HOME="$HOME" USER="$USER" LOGNAME="${LOGNAME:-$USER}" TMPDIR="${TMPDIR:-/tmp}" \
    SHELL=/bin/bash TERM=dumb LANG=en_US.UTF-8 \
    PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin:$HOME/.local/bin" \
    claude -p "$prompt" --model "$MODEL" --output-format stream-json --verbose \
      --permission-mode bypassPermissions --setting-sources project,local \
      --strict-mcp-config --no-session-persistence \
      > "$dir/transcript.jsonl" 2> "$dir/stderr.log" &
  pid=$!
  ( sleep "$TIMEOUT_SECONDS" && kill "$pid" 2>/dev/null && echo timeout > "$dir/timed-out" ) &
  watchdog=$!
  rc=0
  wait "$pid" || rc=$?
  kill "$watchdog" 2>/dev/null || true
  echo "$rc" > "$dir/exit"
)
echo "run-replicate: $id finished (exit $(cat "$dir/exit"))"
