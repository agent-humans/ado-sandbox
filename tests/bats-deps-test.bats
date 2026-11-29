#!/usr/bin/env bats
# Requirement: decision 0034. bats-core, bats-support, bats-assert and
# bats-file are pnpm devDependencies from their GitHub release tags, pinned to
# commits by pnpm-lock.yaml; none comes from the npm registry (npm's bats-file
# is a security placeholder). tests/run-all.sh and tests/helpers/common.bash
# use node_modules/ and say "pnpm install" when it's missing. vendor/bats/ is
# gone.
# Covers: package.json pnpm-lock.yaml

setup() {
  load helpers/common
}

LIBS=(bats bats-support bats-assert bats-file)

repo_of() { [[ "$1" == bats ]] && echo bats-core || echo "$1"; }

@test "package.json takes bats and its libraries from their GitHub tags" {
  local lib
  for lib in "${LIBS[@]}"; do
    grep -qE "\"$lib\": *\"github:bats-core/$(repo_of "$lib")#v[0-9]+\.[0-9]+\.[0-9]+\"" "$REPO_ROOT/package.json" \
      || fail "package.json doesn't take $lib from a bats-core GitHub tag"
  done
}

@test "pnpm-lock.yaml pins each bats package to a GitHub commit with an integrity hash" {
  local lib
  for lib in "${LIBS[@]}"; do
    grep -qE "^  $lib@https://codeload\.github\.com/bats-core/$(repo_of "$lib")/tar\.gz/[0-9a-f]{40}:" "$REPO_ROOT/pnpm-lock.yaml" \
      || fail "pnpm-lock.yaml doesn't pin $lib to a GitHub commit"
  done
  run grep -cE 'gitHosted: true, integrity: sha512-' "$REPO_ROOT/pnpm-lock.yaml"
  assert_success
  (( output >= 4 )) || fail "expected 4 integrity hashes for GitHub packages, found $output"
}

@test "no bats package comes from the npm registry (npm's bats-file is a security placeholder)" {
  run grep -E '0\.0\.1-security|registry\.npmjs\.org/bats|^  bats(-support|-assert|-file)?@[0-9]' "$REPO_ROOT/pnpm-lock.yaml"
  assert_failure
}

@test "the installed bats is 1.14.0 and runs from node_modules" {
  assert_file_exists "$REPO_ROOT/node_modules/.bin/bats"
  run "$REPO_ROOT/node_modules/.bin/bats" --version
  assert_success
  assert_output "Bats 1.14.0"
}

@test "the vendored copy is gone" {
  assert_not_exists "$REPO_ROOT/vendor/bats"
  run git -C "$REPO_ROOT" ls-files vendor
  assert_output ""
}

@test "tests/run-all.sh runs bats from node_modules" {
  run grep -F 'node_modules/.bin/bats' "$REPO_ROOT/tests/run-all.sh"
  assert_success
}

@test "tests/run-all.sh says to run pnpm install when node_modules is missing" {
  local T
  T="$(make_repo AGENTS.md tests/run-all.sh tests/helpers)"
  printf '#!/usr/bin/env bats\n@test "x" { true; }\n' > "$T/tests/x-test.bats"
  run bash "$T/tests/run-all.sh"
  assert_failure
  assert_output --partial "pnpm install"
}

@test "tests/helpers/common.bash says to run pnpm install when node_modules is missing" {
  local T
  T="$(make_repo AGENTS.md tests/helpers)"
  printf '#!/usr/bin/env bats\nsetup() { load helpers/common; }\n@test "x" { true; }\n' > "$T/tests/x-test.bats"
  run "$BATS_ROOT/bin/bats" "$T/tests/x-test.bats"
  assert_failure
  assert_output --partial "pnpm install"
}
