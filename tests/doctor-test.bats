#!/usr/bin/env bats
# Requirement: decision 0024. scripts/doctor.sh reports which tools the
# project needs are available, so a new session doesn't have to rediscover the
# environment. It only reports: it never fails and never installs anything.
# Covers: scripts/doctor.sh

setup() {
  load helpers/common
  T="$(make_repo scripts/doctor.sh vendor/bats)"
}

doctor() { bash "$T/scripts/doctor.sh" "$@"; }

@test "runs, exits 0 and reports every tool the project needs" {
  run doctor
  assert_success
  local tool
  # node, pnpm and biome: decisions 0029 and 0030.
  for tool in bash git docker "docker compose" python3 pyyaml shellcheck bats node pnpm biome; do
    grep -qE "^(ok|missing) +${tool}( |\$)" <<< "$output" || fail "no ok/missing line for: $tool"
  done
}

@test "every line starts with ok, missing or a note" {
  run bash -c "bash '$T/scripts/doctor.sh' | grep -vcE '^(ok|missing|note) '"
  assert_output 0
}

@test "reports the vendored bats with its version" {
  run doctor
  assert_output --regexp 'ok +bats .*1\.14\.0'
}

@test "reports a tool that isn't on PATH as missing, even with an empty PATH" {
  mkdir -p "$BATS_TEST_TMPDIR/empty"
  run env PATH="$BATS_TEST_TMPDIR/empty" "$BASH" "$T/scripts/doctor.sh"
  assert_success
  assert_output --regexp 'missing +docker( |$)'
  assert_output --regexp 'missing +git( |$)'
}

@test "--markdown prints a table for docs/progress.md" {
  run doctor --markdown
  assert_success
  assert_output --partial "| Tool | Status |"
  assert_output --partial "| bats |"
}
