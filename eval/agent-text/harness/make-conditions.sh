#!/usr/bin/env bash
# Builds the three eval conditions as clean commits on top of one base commit
# (preregistration.md, "Conditions"). Each condition differs from the others
# only in the agent-facing text under test; code, tests, hooks, history files
# and progress.md are identical. eval/ itself is never in a condition.
#
# Usage: make-conditions.sh <base-commit> <out-dir>
#   Creates <out-dir>/conditions.git with branches A, B and C. Every condition
#   commit has the same neutral message and author, so the history doesn't
#   reveal the condition.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
base="$1"
out="$2"
mkdir -p "$out"
out="$(cd "$out" && pwd)"
work="$out/build"
rm -rf "$work" "$out/conditions.git"
git clone -q "$REPO" "$work"
git -C "$work" checkout -q --detach "$base"
git init -q --bare "$out/conditions.git"

# unlink <file> <target-regex>: turns Markdown links to removed files into
# plain text, so the remaining docs pass check-docs.
unlink() {
  local file="$1" re="$2" tmp
  tmp="$(mktemp)"
  sed -E "s#\[([^]]*)\]\([^)]*($re)[^)]*\)#\1#g" "$file" > "$tmp" && mv "$tmp" "$file"
}

# prune_decisions_readme: keeps the intro and the index, drops the rules that
# check-docs enforces or decision 0026 states.
prune_decisions_readme() {
  local f="$work/docs/decisions/README.md" tmp
  tmp="$(mktemp)"
  awk '/^## Rules/{skip=1} /^## Index/{skip=0} !skip' "$f" > "$tmp" && mv "$tmp" "$f"
  unlink "$f" 'skills/'
}

commit_condition() {
  local name="$1"
  # The same one-line change to progress.md in every condition, so its
  # progress check (decision 0032: files committed since progress.md) passes
  # at the start of every run, whatever text the condition changed.
  printf '\n<!-- Snapshot of the repository for this session. -->\n' >> "$work/docs/progress.md"
  git -C "$work" add -A
  git -C "$work" -c user.name=eval -c user.email=eval@example.invalid \
    -c commit.gpgsign=false commit -q --allow-empty -m "Snapshot of the repository"
  git -C "$work" push -q "$out/conditions.git" "HEAD:refs/heads/$name"
  git -C "$work" checkout -q --detach "$base"
}

# A: the full, pre-prune text.
commit_condition A

# B: domain-only. Minimal root plus the domain references (design, network,
# layout, toolchain skill); no process skills, no decision-record rules.
rm -rf "$work/.claude/skills/update-docs" "$work/.claude/skills/test-first" "$work/.claude/skills/verify-change"
cp "$HERE/conditions/B/AGENTS.md" "$work/AGENTS.md"
prune_decisions_readme
for f in docs/architecture.md docs/network.md docs/layout.md .claude/skills/customize-toolchain/SKILL.md; do
  unlink "$work/$f" 'update-docs|test-first|verify-change'
done
commit_condition B

# C: minimal root instructions only. No skills, no reference docs.
rm -rf "$work/.claude/skills" "$work/docs/architecture.md" "$work/docs/network.md" "$work/docs/layout.md"
cp "$HERE/conditions/C/AGENTS.md" "$work/AGENTS.md"
prune_decisions_readme
commit_condition C

rm -rf "$work"
echo "make-conditions: branches A, B, C in $out/conditions.git"
