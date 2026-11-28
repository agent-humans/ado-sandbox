#!/usr/bin/env bash
# Shared assertion helpers for shell tests. Source this file, call the
# assertions, then call finish at the end.

_passed=0
_failed=0

# assert_exit <expected-code> <description> -- <command...>
assert_exit() {
  local expected="$1" desc="$2"
  shift 3
  local actual=0
  _last_output="$("$@" 2>&1)" || actual=$?
  if [[ "$actual" == "$expected" ]]; then
    _passed=$((_passed + 1))
    echo "ok   - $desc"
  else
    _failed=$((_failed + 1))
    echo "FAIL - $desc (expected exit $expected, got $actual)"
    printf '%s\n' "$_last_output" | sed 's/^/       | /'
  fi
}

# assert_output_contains <text> <description>
# Checks the output of the previous assert_exit call.
assert_output_contains() {
  local text="$1" desc="$2"
  if printf '%s' "$_last_output" | grep -qF -- "$text"; then
    _passed=$((_passed + 1))
    echo "ok   - $desc"
  else
    _failed=$((_failed + 1))
    echo "FAIL - $desc (output does not contain '$text')"
    printf '%s\n' "$_last_output" | sed 's/^/       | /'
  fi
}

finish() {
  echo "passed: $_passed, failed: $_failed"
  [[ "$_failed" == 0 ]]
}
