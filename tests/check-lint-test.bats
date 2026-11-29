#!/usr/bin/env bats
# Requirement: decision 0030. Biome lints and formats every file type it
# supports, configured by biome.json, pinned in package.json, run by
# scripts/check-lint.sh (pnpm lint) and by a Claude Code Stop hook.
# Decision 0029: pnpm is the root package manager, pinned by packageManager,
# with a committed pnpm-lock.yaml and a git-ignored node_modules/.
# Covers: scripts/check-lint.sh package.json pnpm-lock.yaml biome.json

setup() {
  load helpers/common
  T="$(make_repo scripts/check-lint.sh package.json biome.json .gitignore)"
  ln -s "$REPO_ROOT/node_modules" "$T/node_modules"
}

lint() { bash "$T/scripts/check-lint.sh" "$@"; }
bad_json() { mkdir -p "$(dirname "$T/$1")"; printf '{"a":1,\n"b":2}' > "$T/$1"; }

@test "the real repository passes the Biome check" {
  run bash "$REPO_ROOT/scripts/check-lint.sh"
  assert_success
  assert_output --partial "check-lint: OK"
}

@test "package.json pins pnpm with packageManager" {
  run grep -E '"packageManager": *"pnpm@[0-9]+\.[0-9]+\.[0-9]+"' "$REPO_ROOT/package.json"
  assert_success
}

@test "package.json pins Biome to an exact version and runs the check as pnpm lint" {
  run grep -E '"@biomejs/biome": *"[0-9]+\.[0-9]+\.[0-9]+"' "$REPO_ROOT/package.json"
  assert_success
  run grep -F '"lint": "bash scripts/check-lint.sh"' "$REPO_ROOT/package.json"
  assert_success
}

@test "pnpm-lock.yaml is committed and pins Biome" {
  assert_file_exists "$REPO_ROOT/pnpm-lock.yaml"
  run git -C "$REPO_ROOT" ls-files --error-unmatch pnpm-lock.yaml
  assert_success
  run grep -F '@biomejs/biome' "$REPO_ROOT/pnpm-lock.yaml"
  assert_success
}

@test "node_modules is git-ignored" {
  run git -C "$REPO_ROOT" check-ignore -q node_modules
  assert_success
}

@test "a clean copy passes" {
  run lint
  assert_success
  assert_output --partial "check-lint: OK"
}

@test "a badly formatted JSON file fails, naming the file" {
  bad_json settings/bad.json
  run lint
  assert_failure 1
  assert_output --partial "bad.json"
}

@test "a lint error in a JavaScript file fails" {
  echo 'debugger;' > "$T/app.js"
  run lint
  assert_failure 1
  assert_output --partial "noDebugger"
}

@test "files under vendor/ are not checked" {
  bad_json vendor/lib/bad.json
  run lint
  assert_success
}

@test "a badly formatted YAML file fails" {
  printf 'key:   value\n' > "$T/odd.yml"
  run lint
  assert_failure 1
  assert_output --partial "odd.yml"
}

@test "file types Biome doesn't support are skipped" {
  printf 'not  formatted\n' > "$T/notes.unknownext"
  run lint
  assert_success
}

# Requirement: decision 0030. Markdown is excluded: Biome's formatter would
# rewrite append-only decision records (0026) and the `| --- |` table style
# the update-docs skill requires.
@test "Markdown files are not checked" {
  printf '# T\n\n| A | B |\n| --- | --- |\n| long cell | x |\n' > "$T/notes.md"
  run lint
  assert_success
}

@test "the check never changes files" {
  bad_json bad.json
  local before
  before="$(cat "$T/bad.json")"
  run lint
  assert_failure 1
  assert_equal "$(cat "$T/bad.json")" "$before"
}

@test "without Biome installed it fails and says to run pnpm install" {
  rm "$T/node_modules"
  run lint
  assert_failure 1
  assert_output --partial "pnpm install"
}

@test "--hook stop blocks with exit 2 when the check fails" {
  bad_json bad.json
  run bash -c "echo '{}' | bash '$T/scripts/check-lint.sh' --hook stop"
  assert_failure 2
  assert_output --partial "bad.json"
}

@test "--hook stop doesn't block twice in a row" {
  bad_json bad.json
  run bash -c "echo '{\"stop_hook_active\": true}' | bash '$T/scripts/check-lint.sh' --hook stop"
  assert_success
}

@test "--hook stop is quiet when the check passes" {
  run bash -c "echo '{}' | bash '$T/scripts/check-lint.sh' --hook stop"
  assert_success
  assert_output ""
}
