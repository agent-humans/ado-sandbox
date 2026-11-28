#!/usr/bin/env bash
# Tests for scripts/check-tests.sh and scripts/hooks/tests-hook.sh.
# Requirement: AGENTS.md "Test first"; decisions 0016 and 0018. An artifact
# can't be written unless a test file under tests/ named *-test.<ext>
# declares that it covers it.
# Covers: scripts/check-tests.sh scripts/hooks/tests-hook.sh
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/.." && pwd)"
# shellcheck source=tests/lib/assert.sh
source "$HERE/lib/assert.sh"

# Build a throwaway repository with the scripts under test and the real
# artifact-paths list.
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
mkdir -p "$T/scripts/hooks" "$T/tests" "$T/sandbox" "$T/docs"
cp "$REPO/scripts/check-tests.sh" "$T/scripts/" 2>/dev/null
cp "$REPO/scripts/hooks/tests-hook.sh" "$T/scripts/hooks/" 2>/dev/null
cp "$REPO/scripts/hooks/failure-hook.sh" "$T/scripts/hooks/" 2>/dev/null
cp "$REPO/tests/artifact-paths.txt" "$T/tests/" 2>/dev/null
# The copied scripts are artifacts themselves, so cover them as the real
# repository does (this file's Covers line).
printf '# Covers: scripts/check-tests.sh scripts/hooks/tests-hook.sh scripts/hooks/failure-hook.sh\n' > "$T/tests/tooling-test.sh"
CHECK=(bash "$T/scripts/check-tests.sh")
HOOK=(bash "$T/scripts/hooks/tests-hook.sh")

hook_input() { printf '{"tool_name":"Write","tool_input":{"file_path":"%s"}}' "$1"; }
run_hook() { hook_input "$2" | "${HOOK[@]}" "$1"; }

echo "# check-tests.sh, single paths"
assert_exit 0 "non-artifact path (docs) needs no test" -- "${CHECK[@]}" docs/notes.md
assert_exit 1 "artifact with no covering test is refused" -- "${CHECK[@]}" sandbox/entrypoint.sh
assert_output_contains "sandbox/entrypoint.sh" "refusal names the artifact"
assert_output_contains "Covers:" "refusal explains how to declare coverage"

printf '#!/usr/bin/env bash\n# Covers: sandbox/*\n' > "$T/tests/sandbox-test.sh"
assert_exit 0 "artifact covered by a matching test is allowed" -- "${CHECK[@]}" sandbox/entrypoint.sh
assert_exit 0 "absolute path inside the repo is understood" -- "${CHECK[@]}" "$T/sandbox/entrypoint.sh"
if command -v cygpath >/dev/null 2>&1; then
  assert_exit 0 "Windows path inside the repo is understood" -- "${CHECK[@]}" "$(cygpath -w "$T/sandbox/entrypoint.sh")"
fi
assert_exit 1 "a test covering other paths doesn't count" -- "${CHECK[@]}" Dockerfile

printf '# Covers: Dockerfile\n' > "$T/tests/fixtures-not-a-test.txt"
assert_exit 1 "Covers lines outside *-test files don't count" -- "${CHECK[@]}" Dockerfile

printf '# Covers: Dockerfile\n' > "$T/tests/test_legacy.sh"
assert_exit 1 "old-style test_* files don't count (format is *-test)" -- "${CHECK[@]}" Dockerfile
rm "$T/tests/test_legacy.sh"

mkdir -p "$T/tests/fixtures"
printf '# Covers: Dockerfile\n' > "$T/tests/fixtures/sample-test.sh"
assert_exit 1 "*-test files under tests/fixtures/ don't count" -- "${CHECK[@]}" Dockerfile
rm -rf "$T/tests/fixtures"

mkdir -p "$T/tests/unit"
printf '# Covers: compose.yaml\n' > "$T/tests/unit/run-pipeline-test.py"
assert_exit 0 "a Python *-test.py file in a subfolder counts" -- "${CHECK[@]}" compose.yaml

echo "# check-tests.sh --all"
touch "$T/sandbox/entrypoint.sh"
assert_exit 0 "--all passes when every artifact is covered" -- "${CHECK[@]}" --all
mkdir -p "$T/bin" && touch "$T/bin/run-sandbox"
assert_exit 1 "--all fails on an uncovered artifact" -- "${CHECK[@]}" --all
assert_output_contains "bin/run-sandbox" "--all names the uncovered artifact"
rm -rf "$T/bin"

echo "# tests-hook.sh"
assert_exit 2 "pre hook blocks writing an uncovered artifact" -- run_hook pre "$T/Dockerfile"
# Requirement: decision 0021, hook blocks are process checks, not failed
# implementation attempts, so they are not recorded in docs/failures.md.
assert_exit 1 "a blocked write is not recorded in docs/failures.md" -- test -f "$T/docs/failures.md"
assert_exit 0 "pre hook allows writing a covered artifact" -- run_hook pre "$T/sandbox/run-pipeline.py"
assert_exit 0 "pre hook ignores non-artifacts" -- run_hook pre "$T/docs/notes.md"
assert_exit 0 "pre hook allows writing a test file" -- run_hook pre "$T/tests/new-test.sh"
mkdir -p "$T/bin" && touch "$T/bin/run-sandbox"
assert_exit 2 "stop hook blocks when an artifact is uncovered" -- bash -c "echo '{}' | bash '$T/scripts/hooks/tests-hook.sh' stop"
assert_exit 1 "a blocked stop is not recorded in docs/failures.md" -- test -f "$T/docs/failures.md"
assert_exit 0 "stop hook doesn't block twice in a row" -- bash -c "echo '{\"stop_hook_active\": true}' | bash '$T/scripts/hooks/tests-hook.sh' stop"
rm -rf "$T/bin"

echo "# tests-hook.sh when check-tests.sh itself is broken"
# A broken checker must not lock out its own repair (pre lets the write
# through, with a warning), but must not silently disable enforcement either
# (stop still blocks).
cp "$T/scripts/check-tests.sh" "$T/check-tests.sh.good"
printf '#!/usr/bin/env bash\necho "syntax error near unexpected token" >&2\nexit 2\n' > "$T/scripts/check-tests.sh"
assert_exit 0 "pre hook lets writes through when the checker crashes" -- run_hook pre "$T/scripts/check-tests.sh"
assert_output_contains "check-tests.sh is broken" "pre hook warns that the checker is broken"
assert_exit 2 "stop hook blocks when the checker crashes" -- bash -c "echo '{}' | bash '$T/scripts/hooks/tests-hook.sh' stop"
assert_output_contains "check-tests.sh is broken" "stop hook says the checker is broken"
cp "$T/check-tests.sh.good" "$T/scripts/check-tests.sh"

finish
