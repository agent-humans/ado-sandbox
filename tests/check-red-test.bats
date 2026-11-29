#!/usr/bin/env bats
# Requirement: decision 0023. A test must be able to fail: with the artifacts
# it covers removed, it must not pass. scripts/check-red.sh proves this in a
# throwaway copy of the repository, so a vacuous test (one that passes without
# its artifacts) is caught.
# Covers: scripts/check-red.sh

setup() {
  load helpers/common
  T="$(make_repo scripts/check-red.sh)"
  ln -s "$REPO_ROOT/node_modules" "$T/node_modules"
  mkdir -p "$T/sandbox" "$T/tests"
  printf '#!/usr/bin/env bash\necho tool\n' > "$T/sandbox/tool.sh"
  cat > "$T/tests/good-test.bats" <<'EOF'
#!/usr/bin/env bats
# Covers: sandbox/tool.sh
@test "the tool runs" {
  run bash "$BATS_TEST_DIRNAME/../sandbox/tool.sh"
  [ "$status" -eq 0 ]
  [ "$output" = "tool" ]
}
EOF
  cat > "$T/tests/vacuous-test.bats" <<'EOF'
#!/usr/bin/env bats
# Covers: sandbox/tool.sh
@test "always passes" {
  true
}
EOF
  cat > "$T/tests/future-test.bats" <<'EOF'
#!/usr/bin/env bats
# Covers: bin/not-written-yet
@test "covers an artifact that doesn't exist yet" {
  run bash "$BATS_TEST_DIRNAME/../bin/not-written-yet"
  [ "$status" -eq 0 ]
}
EOF
  touch -t 202001010000 "$T/sandbox/tool.sh"
}

red() { bash "$T/scripts/check-red.sh" "$@"; }

@test "a test that fails without its artifacts is proven red" {
  run red tests/good-test.bats
  assert_success
  assert_output --partial "red OK"
  assert_output --partial "tests/good-test.bats"
}

@test "a vacuous test that passes without its artifacts is caught" {
  run red tests/vacuous-test.bats
  assert_failure 1
  assert_output --partial "tests/vacuous-test.bats"
  assert_output --partial "still passes"
}

# Requirement: decision 0034. A test that fails only because bats can't run
# must never count as red.
@test "without node_modules it fails and says to run pnpm install, instead of reporting red" {
  rm "$T/node_modules"
  run red tests/vacuous-test.bats
  assert_failure 1
  assert_output --partial "pnpm install"
  refute_output --partial "red OK"
}

@test "a test whose artifacts don't exist yet is skipped, not failed" {
  run red tests/future-test.bats
  assert_success
  assert_output --partial "skip"
}

@test "--all checks every test and fails if any is vacuous" {
  run red --all
  assert_failure 1
  assert_output --partial "good-test.bats"
  assert_output --partial "vacuous-test.bats"
}

@test "the real repository is never modified" {
  red tests/good-test.bats
  assert_file_exists "$T/sandbox/tool.sh"
  run cat "$T/sandbox/tool.sh"
  assert_output --partial "echo tool"
}

@test "a file that isn't a bats test is refused" {
  run red sandbox/tool.sh
  assert_failure
  assert_output --partial "not a"
}
