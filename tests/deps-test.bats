#!/usr/bin/env bats
# Requirement: decision 0030. bats-core and its libraries are pnpm
# devDependencies from release tags in the bats-core organization on GitHub,
# pinned to commits by pnpm-lock.yaml; pnpm is named by packageManager;
# node_modules/ is git-ignored; vendor/bats/ is gone; tests/run-all.sh and
# tests/helpers/common.bash use node_modules and say to run pnpm install when
# it's missing.
# Covers: package.json pnpm-lock.yaml

setup() {
  load helpers/common
}

@test "package.json installs the four bats packages from bats-core release tags on GitHub" {
  run cat "$REPO_ROOT/package.json"
  assert_success
  assert_output --partial '"bats": "github:bats-core/bats-core#v1.14.0"'
  assert_output --partial '"bats-support": "github:bats-core/bats-support#v0.3.0"'
  assert_output --partial '"bats-assert": "github:bats-core/bats-assert#v2.2.4"'
  assert_output --partial '"bats-file": "github:bats-core/bats-file#v0.4.0"'
}

@test "package.json names the expected pnpm version in packageManager" {
  run cat "$REPO_ROOT/package.json"
  assert_output --regexp '"packageManager": "pnpm@[0-9]+\.[0-9]+\.[0-9]+"'
}

@test "pnpm-lock.yaml pins every bats package to a commit" {
  local repo
  for repo in bats-core bats-support bats-assert bats-file; do
    grep -qE "bats-core/${repo}[^[:space:]]*[0-9a-f]{40}" "$REPO_ROOT/pnpm-lock.yaml" \
      || fail "pnpm-lock.yaml doesn't pin bats-core/${repo} to a commit"
  done
}

@test "node_modules is git-ignored" {
  # node_modules/<package> is a pnpm symlink, which git won't look inside.
  run git -C "$REPO_ROOT" check-ignore -q node_modules
  assert_success
}

@test "the vendored copy of bats is gone" {
  [[ ! -e "$REPO_ROOT/vendor/bats" ]] || fail "vendor/bats still exists"
}

@test "tests/run-all.sh is committed as executable" {
  run git -C "$REPO_ROOT" ls-files -s tests/run-all.sh
  assert_output --regexp '^100755 '
}

# make_runner_repo: a throwaway repository with tests/run-all.sh and one test.
make_runner_repo() {
  T="$(make_repo tests/run-all.sh)"
  printf '#!/usr/bin/env bats\n@test "x" { true; }\n' > "$T/tests/one-test.bats"
}

@test "run-all.sh runs bats from node_modules/.bin" {
  make_runner_repo
  mkdir -p "$T/node_modules/.bin"
  printf '#!/usr/bin/env bash\necho "fake bats: $*"\n' > "$T/node_modules/.bin/bats"
  chmod +x "$T/node_modules/.bin/bats"
  run bash "$T/tests/run-all.sh"
  assert_success
  assert_output --partial "fake bats: tests/one-test.bats"
}

@test "run-all.sh without node_modules fails and says to run pnpm install" {
  make_runner_repo
  run bash "$T/tests/run-all.sh"
  assert_failure
  assert_output --partial "pnpm install"
}

@test "common.bash without node_modules fails and says to run pnpm install" {
  T="$(make_repo tests/helpers/common.bash)"
  touch "$T/AGENTS.md"
  printf '#!/usr/bin/env bats\nsetup() { load helpers/common; }\n@test "x" { true; }\n' > "$T/tests/one-test.bats"
  run "$REPO_ROOT/node_modules/.bin/bats" "$T/tests/one-test.bats"
  assert_failure
  assert_output --partial "pnpm install"
}
