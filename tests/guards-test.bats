#!/usr/bin/env bats
# Requirement: decision 0023. The enforcement can't be switched off silently:
# scripts/check-guards.sh verifies that the Claude Code hooks are configured,
# that tests/artifact-paths.txt keeps its required entries, and that the
# enforcement files exist. It runs before a turn ends (blocking) and when a
# session starts (warning). Decision 0027: the hook scripts live in
# .claude/hooks/.
# Covers: scripts/check-guards.sh .claude/settings.json

REQUIRED_FILES=(
  scripts/check-docs.sh scripts/check-tests.sh scripts/check-guards.sh scripts/check-red.sh
  .claude/hooks/docs-hook.sh .claude/hooks/tests-hook.sh .claude/hooks/failure-hook.sh
  .claude/hooks/context-hook.sh package.json pnpm-lock.yaml tests/run-all.sh tests/helpers/common.bash
  scripts/check-lint.sh
  scripts/check-conventions.sh .claude/hooks/bash-hook.sh .github/workflows/checks.yml
  scripts/session.sh scripts/gen-registries.sh
)

setup() {
  load helpers/common
  T="$BATS_TEST_TMPDIR/repo"
  mkdir -p "$T/scripts" "$T/.claude" "$T/tests"
  cp "$REPO_ROOT/scripts/check-guards.sh" "$T/scripts/" 2>/dev/null || true
  cp "$REPO_ROOT/.claude/settings.json" "$T/.claude/"
  cp "$REPO_ROOT/tests/artifact-paths.txt" "$T/tests/"
  local f
  for f in "${REQUIRED_FILES[@]}"; do
    [[ -e "$T/$f" ]] && continue
    mkdir -p "$(dirname "$T/$f")" && touch "$T/$f"
  done
}

guards() { bash "$T/scripts/check-guards.sh" "$@"; }
drop_line() { grep -vF -- "$2" "$T/$1" > "$T/$1.tmp"; mv "$T/$1.tmp" "$T/$1"; }

@test "the real repository passes its guards" {
  run bash "$REPO_ROOT/scripts/check-guards.sh"
  assert_success
  assert_output --partial "check-guards: OK"
}

@test "a copy of the real configuration passes" {
  run guards
  assert_success
}

@test "a missing PreToolUse tests hook fails" {
  drop_line .claude/settings.json 'tests-hook.sh\" pre'
  run guards
  assert_failure 1
  assert_output --partial "tests-hook.sh pre"
}

@test "missing Stop hooks fail" {
  drop_line .claude/settings.json 'docs-hook.sh\" stop'
  drop_line .claude/settings.json 'check-guards.sh\" --hook stop'
  run guards
  assert_failure 1
  assert_output --partial "docs-hook.sh stop"
  assert_output --partial "check-guards.sh --hook stop"
}

# Requirement: decision 0033; shared-files spec, Acceptance 8.
@test "A8: a missing SessionStart session.sh recent hook fails" {
  drop_line .claude/settings.json 'scripts/session.sh\" recent'
  run guards
  assert_failure 1
  assert_output --partial "session.sh recent (SessionStart)"
}

@test "A8: a missing Stop session.sh check hook fails" {
  drop_line .claude/settings.json 'scripts/session.sh\" check --hook stop'
  run guards
  assert_failure 1
  assert_output --partial "session.sh check --hook stop (Stop)"
}

@test "A8: a missing scripts/session.sh fails" {
  rm "$T/scripts/session.sh"
  run guards
  assert_failure 1
  assert_output --partial "enforcement file missing: scripts/session.sh"
}

@test "a missing scripts/gen-registries.sh fails (decision 0055)" {
  rm "$T/scripts/gen-registries.sh"
  run guards
  assert_failure 1
  assert_output --partial "enforcement file missing: scripts/gen-registries.sh"
}

@test "missing failure and context hooks fail" {
  drop_line .claude/settings.json 'failure-hook.sh\" record'
  drop_line .claude/settings.json 'context-hook.sh'
  run guards
  assert_failure 1
  assert_output --partial "failure-hook.sh record"
  assert_output --partial "context-hook.sh"
}

# Requirement: decision 0030. The Biome check runs as a Stop hook, its
# configuration files are artifacts, and its script must exist.
@test "a missing Biome Stop hook fails" {
  drop_line .claude/settings.json 'check-lint.sh\" --hook stop'
  run guards
  assert_failure 1
  assert_output --partial "check-lint.sh --hook stop"
}

@test "the Biome configuration's artifact patterns removed from tests/artifact-paths.txt fail" {
  drop_line tests/artifact-paths.txt 'package.json'
  drop_line tests/artifact-paths.txt 'pnpm-lock.yaml'
  drop_line tests/artifact-paths.txt 'biome.json'
  run guards
  assert_failure 1
  assert_output --partial "artifact pattern missing from tests/artifact-paths.txt: package.json"
  assert_output --partial "artifact pattern missing from tests/artifact-paths.txt: pnpm-lock.yaml"
  assert_output --partial "artifact pattern missing from tests/artifact-paths.txt: biome.json"
}

# Requirement: decision 0034. The test runner comes from package.json and
# pnpm-lock.yaml, so they are enforcement files.
@test "a missing pnpm-lock.yaml fails" {
  rm "$T/pnpm-lock.yaml"
  run guards
  assert_failure 1
  assert_output --partial "enforcement file missing: pnpm-lock.yaml"
}

@test "a missing check-lint.sh fails" {
  rm "$T/scripts/check-lint.sh"
  run guards
  assert_failure 1
  assert_output --partial "scripts/check-lint.sh"
}

@test "missing Bash and conventions hooks fail (decision 0036)" {
  drop_line .claude/settings.json 'bash-hook.sh\" pre'
  drop_line .claude/settings.json 'check-conventions.sh\" --hook stop'
  run guards
  assert_failure 1
  assert_output --partial "bash-hook.sh pre"
  assert_output --partial "check-conventions.sh --hook stop"
}

@test "a missing CI workflow, or its artifact pattern, fails (decision 0036)" {
  rm "$T/.github/workflows/checks.yml"
  drop_line tests/artifact-paths.txt '.github/workflows/*'
  run guards
  assert_failure 1
  assert_output --partial ".github/workflows/checks.yml"
  assert_output --partial "artifact pattern missing from tests/artifact-paths.txt: .github/workflows/*"
}

@test "invalid settings JSON fails" {
  command -v python3 >/dev/null 2>&1 || command -v python >/dev/null 2>&1 || skip "needs Python to check JSON"
  printf '{ "hooks": ' > "$T/.claude/settings.json"
  run guards
  assert_failure 1
  assert_output --partial "not valid JSON"
}

@test "a required artifact pattern removed from tests/artifact-paths.txt fails" {
  drop_line tests/artifact-paths.txt 'sandbox/*'
  run guards
  assert_failure 1
  assert_output --partial "sandbox/*"
}

@test "the hook scripts' artifact pattern removed from tests/artifact-paths.txt fails" {
  drop_line tests/artifact-paths.txt '.claude/hooks/*'
  run guards
  assert_failure 1
  assert_output --partial ".claude/hooks/*"
}

@test "hooks configured from the old scripts/hooks/ folder fail (decision 0027)" {
  # Portable: BSD sed (macOS) has no GNU-style -i.
  sed 's#\.claude/hooks/#scripts/hooks/#g' "$T/.claude/settings.json" > "$T/settings.tmp"
  mv "$T/settings.tmp" "$T/.claude/settings.json"
  run guards
  assert_failure 1
  assert_output --partial "tests-hook.sh pre"
}

@test "a missing hook script fails" {
  rm "$T/.claude/hooks/failure-hook.sh"
  run guards
  assert_failure 1
  assert_output --partial ".claude/hooks/failure-hook.sh"
}

@test "a missing enforcement file fails" {
  rm "$T/scripts/check-red.sh"
  run guards
  assert_failure 1
  assert_output --partial "scripts/check-red.sh"
}

@test "--hook stop blocks with exit 2 when a guard fails" {
  drop_line tests/artifact-paths.txt 'scripts/*'
  run bash -c "echo '{}' | bash '$T/scripts/check-guards.sh' --hook stop"
  assert_failure 2
  assert_output --partial "scripts/*"
}

@test "--hook stop doesn't block twice in a row" {
  drop_line tests/artifact-paths.txt 'scripts/*'
  run bash -c "echo '{\"stop_hook_active\": true}' | bash '$T/scripts/check-guards.sh' --hook stop"
  assert_success
}

@test "--hook session warns but never blocks" {
  drop_line tests/artifact-paths.txt 'scripts/*'
  run bash -c "echo '{}' | bash '$T/scripts/check-guards.sh' --hook session"
  assert_success
  assert_output --partial "WARNING"
}

@test "--hook session is quiet when everything is in place" {
  run bash -c "echo '{}' | bash '$T/scripts/check-guards.sh' --hook session"
  assert_success
  assert_output ""
}
