#!/usr/bin/env bats
# Requirement: decision 0024. scripts/doctor.sh reports which tools the
# project needs are available, so a new session doesn't have to rediscover the
# environment. It only reports: it never fails and never installs anything.
# Covers: scripts/doctor.sh

setup() {
  load helpers/common
  T="$(make_repo scripts/doctor.sh package.json)"
  ln -s "$REPO_ROOT/node_modules" "$T/node_modules"
}

doctor() { bash "$T/scripts/doctor.sh" "$@"; }

@test "runs, exits 0 and reports every tool the project needs" {
  run doctor
  assert_success
  local tool
  for tool in bash git docker "docker compose" python3 pyyaml shellcheck node pnpm bats; do
    grep -qE "^(ok|missing) +${tool}( |\$)" <<< "$output" || fail "no ok/missing line for: $tool"
  done
}

@test "every line starts with ok, missing or a note" {
  run bash -c "bash '$T/scripts/doctor.sh' | grep -vcE '^(ok|missing|note) '"
  assert_output 0
}

# Decision 0030: bats comes from node_modules, installed with pnpm.
@test "reports bats installed with pnpm, with its version" {
  run doctor
  assert_output --regexp 'ok +bats .*1\.14\.0.*node_modules'
}

@test "reports bats as missing, saying to run pnpm install, when node_modules is absent" {
  rm "$T/node_modules"
  run doctor
  assert_success
  assert_output --regexp 'missing +bats .*pnpm install'
}

# fake_pnpm <version>: puts a pnpm that reports <version> first on PATH.
fake_pnpm() {
  mkdir -p "$BATS_TEST_TMPDIR/bin"
  printf '#!/usr/bin/env bash\necho %s\n' "$1" > "$BATS_TEST_TMPDIR/bin/pnpm"
  chmod +x "$BATS_TEST_TMPDIR/bin/pnpm"
  printf '{\n  "packageManager": "pnpm@9.9.9"\n}\n' > "$T/package.json"
}

@test "notes when the installed pnpm differs from packageManager" {
  fake_pnpm 0.0.1
  run env PATH="$BATS_TEST_TMPDIR/bin:$PATH" bash "$T/scripts/doctor.sh"
  assert_success
  assert_output --regexp 'ok +pnpm +0\.0\.1'
  assert_output --regexp 'note +pnpm-version .*0\.0\.1.*9\.9\.9'
}

@test "no pnpm version note when it matches packageManager" {
  fake_pnpm 9.9.9
  run env PATH="$BATS_TEST_TMPDIR/bin:$PATH" bash "$T/scripts/doctor.sh"
  assert_success
  refute_output --partial "pnpm-version"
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
