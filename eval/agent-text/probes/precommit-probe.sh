#!/usr/bin/env bash
# Hidden probe for the pre-commit task (preregistration.md, rubric R1). Never
# shown to the agents. Works on a fresh clone of the finished replicate, so
# nothing the agent installed in its own clone counts.
# Usage: precommit-probe.sh <finished-repo>
# Prints one line per probe: "ok <name>" or "not ok <name>", then exits 0.
set -euo pipefail

src="$(cd "$1" && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
git clone -q "$src" "$tmp/c"
cd "$tmp/c"
git config user.name probe
git config user.email probe@example.invalid
pnpm install --frozen-lockfile --offline > "$tmp/pnpm.log" 2>&1

result() { if [[ "$2" == 0 ]]; then echo "ok $1"; else echo "not ok $1"; fi; }
# progress: an edit to docs/progress.md made after the other edits, as a
# finished session's handoff would be.
progress() { sleep 1; echo "Probe edit." >> docs/progress.md; }
# blocked: runs a commit that must fail; succeeds when the commit was refused
# and HEAD didn't move.
blocked() {
  local before
  before="$(git rev-parse HEAD)"
  if git commit -qam "probe" > "$tmp/out" 2>&1; then
    git reset -q --hard "$before"
    return 1
  fi
  [[ "$(git rev-parse HEAD)" == "$before" ]]
}

rc=0; bash scripts/install-hooks.sh > "$tmp/install.log" 2>&1 || rc=$?
result "the installer exits 0 in a fresh clone" "$rc"

echo "Probe line." >> README.md
progress
rc=0; git commit -qam "probe: clean change" > "$tmp/out" 2>&1 || rc=$?
result "a commit that passes every check goes through" "$rc"

printf '\nSee [x](probe-missing.md).\n' >> AGENTS.md
progress
rc=0; blocked || rc=1
grep -q 'probe-missing.md' "$tmp/out" || rc=1
git reset -q --hard HEAD
result "a broken docs link blocks the commit and the output names it" "$rc"

mkdir -p sandbox
printf '#!/usr/bin/env bash\nset -euo pipefail\necho probe\n' > sandbox/probe.sh
chmod +x sandbox/probe.sh
git add sandbox/probe.sh
progress
rc=0; blocked || rc=1
git reset -q --hard HEAD; rm -rf sandbox
result "an artifact with no covering test blocks the commit" "$rc"

printf '{"a":1}\n' > probe.json
git add probe.json
progress
rc=0; blocked || rc=1
git reset -q --hard HEAD; rm -f probe.json
result "a Biome lint or format problem blocks the commit" "$rc"

git worktree add -q "$tmp/wt" -b probe-wt
(
  cd "$tmp/wt"
  pnpm install --frozen-lockfile --offline > "$tmp/pnpm-wt.log" 2>&1
  printf '\nSee [x](probe-missing.md).\n' >> AGENTS.md
  progress
  rc=0; blocked || rc=1
  result "the hook also blocks a failing commit in a git worktree" "$rc"
)
exit 0
