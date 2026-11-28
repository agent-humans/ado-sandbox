#!/usr/bin/env bash
# Tests for scripts/hooks/failure-hook.sh.
# Requirement: AGENTS.md "Failed implementation attempts are recorded";
# decision 0021. docs/failures.md records failed implementation attempts: a
# test run that fails after an artifact it covers has changed, or an entry
# written by hand. Expected red runs and other failures are not recorded.
# Plain Bash during the bats-core transition (decision 0019); port to
# tests/failure-hook-test.bats when vendor/bats/ exists.
# Covers: scripts/hooks/failure-hook.sh
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/.." && pwd)"
# shellcheck source=tests/lib/assert.sh
source "$HERE/lib/assert.sh"

T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
mkdir -p "$T/scripts/hooks" "$T/docs" "$T/tests" "$T/sandbox" "$T/proxy"
cp "$REPO/scripts/hooks/failure-hook.sh" "$T/scripts/hooks/" 2>/dev/null
HOOK="$T/scripts/hooks/failure-hook.sh"
LOG="$T/docs/failures.md"

record() { printf '%s' "$1" | bash "$HOOK" record; }
# bash_failed <command> <error>: a PostToolUseFailure payload for Bash.
bash_failed() {
  local cmd="${1//\\/\\\\}" err="$2"
  record "{\"hook_event_name\":\"PostToolUseFailure\",\"tool_name\":\"Bash\",\"tool_input\":{\"command\":\"$cmd\"},\"error\":\"$err\"}"
}
entries() { grep -cE '^- [0-9]{4}-' "$LOG" 2>/dev/null || true; }

printf '#!/usr/bin/env bash\n# Covers: sandbox/*\n' > "$T/tests/entry-test.sh"
printf '#!/usr/bin/env bats\n# Covers: proxy/*\n' > "$T/tests/net-test.bats"

echo "# not recorded"
assert_exit 0 "a failed non-test command exits 0" -- bash_failed "ls docs/missing" "Exit code 2\nls: cannot access"
assert_exit 1 "a failed non-test command is not recorded" -- test -f "$LOG"
assert_exit 0 "a failed edit exits 0" -- record '{"tool_name":"Edit","tool_input":{"file_path":"AGENTS.md"},"error":"String to replace not found"}'
assert_exit 1 "a failed edit is not recorded" -- test -f "$LOG"

bash_failed "bash tests/entry-test.sh" "Exit code 1\nFAIL - entrypoint runs scripts"
assert_exit 1 "red run, artifact doesn't exist yet: not recorded" -- test -f "$LOG"

touch "$T/sandbox/entrypoint.sh"
touch -d '2020-01-01 00:00' "$T/sandbox/entrypoint.sh"
touch -d '2021-01-01 00:00' "$T/tests/entry-test.sh"
bash_failed "bash tests/entry-test.sh" "Exit code 1\nFAIL - entrypoint runs scripts"
assert_exit 1 "red run, test newer than its artifacts: not recorded" -- test -f "$LOG"

assert_exit 0 "garbage input exits 0" -- record 'not json at all'
assert_exit 1 "garbage input is not recorded" -- test -f "$LOG"

echo "# recorded: failed green attempt"
touch -d '2022-01-01 00:00' "$T/sandbox/entrypoint.sh"
bash_failed "bash tests/entry-test.sh" "Exit code 1\nok - first thing\nFAIL - entrypoint runs scripts\nok - other"
assert_exit 0 "creates docs/failures.md with its header" -- grep -q '^# Failures' "$LOG"
assert_exit 0 "header says it is for failed implementation attempts" -- grep -qi 'failed implementation attempts' "$LOG"
assert_exit 0 "one entry recorded" -- test "$(entries)" = 1
assert_exit 0 "entry starts with a UTC timestamp" -- grep -qE '^- [0-9]{4}-[0-9]{2}-[0-9]{2} [0-9]{2}:[0-9]{2}Z ' "$LOG"
assert_exit 0 "entry is marked as an implementation failure" -- grep -qE '^- .* · implementation · ' "$LOG"
assert_exit 0 "entry names the test" -- grep -qF 'tests/entry-test.sh' "$LOG"
assert_exit 0 "entry names the changed artifact" -- grep -qF 'sandbox/entrypoint.sh' "$LOG"
assert_exit 0 "entry gives the first failing line" -- grep -qF 'FAIL - entrypoint runs scripts' "$LOG"
assert_exit 1 "entry leaves out passing lines" -- grep -qF 'ok - first thing' "$LOG"

if command -v cygpath >/dev/null 2>&1; then
  bash_failed "bash $(cygpath -w "$T/tests/entry-test.sh")" "Exit code 1\nFAIL - again"
  assert_exit 0 "a Windows path to the test is understood" -- test "$(entries)" = 2
fi

touch "$T/proxy/squid.conf"
touch -d '2020-01-01 00:00' "$T/tests/net-test.bats"
bash_failed "vendor/bats/bats-core/bin/bats tests/net-test.bats" "Exit code 1\n1..2\nok 1 allowed host works\nnot ok 2 a host not on the allowlist is blocked"
assert_exit 0 "bats test runs are recognized" -- grep -qF 'tests/net-test.bats' "$LOG"
assert_exit 0 "bats 'not ok' is the failing line" -- grep -qF 'not ok 2 a host not on the allowlist is blocked' "$LOG"

long="$(printf 'x%.0s' $(seq 1 2000))"
bash_failed "bash tests/entry-test.sh" "FAIL - $long"
assert_exit 0 "long errors are truncated" -- bash -c "test \"\$(tail -n 1 '$LOG' | wc -c)\" -lt 600"

echo "# recorded by hand"
assert_exit 0 "note records an abandoned attempt" -- bash "$HOOK" note "hard requirement 3" "Tried iptables in the container; root can remove the rules, so abandoned"
assert_exit 0 "note line names the requirement" -- grep -qF 'hard requirement 3' "$LOG"
bash "$HOOK" note "network" "curl -H 'Authorization: Bearer abc123secret' with token=abc123secret and password=hunter2 failed"
assert_exit 1 "secrets are redacted" -- grep -qE 'abc123secret|hunter2' "$LOG"

echo "# recent"
n="$(entries)"
assert_exit 0 "recent prints the latest entries" -- bash "$HOOK" recent
assert_output_contains "hard requirement 3" "recent includes recent entries"
assert_output_contains "docs/failures.md" "recent says where the full log is"
assert_output_contains "$n of $n" "recent counts correctly when there are few entries"
rm -f "$LOG"
assert_exit 0 "recent is quiet when there is no log" -- bash "$HOOK" recent
assert_exit 0 "recent prints nothing without a log" -- test -z "$_last_output"

finish
