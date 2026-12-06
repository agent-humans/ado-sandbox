#!/usr/bin/env bats
# Requirement: decisions 0021 and 0036. Test runs must reach the failure hook
# with their exit code, so a piped test run is blocked; repository files are
# changed with Edit and Write so the per-edit hooks see them, so in-place
# shell edits (sed -i, perl -i) are blocked. Enforced by a PreToolUse hook
# instead of prose.
# Covers: .claude/hooks/bash-hook.sh

setup() {
  load helpers/common
  T="$(make_repo .claude/hooks/bash-hook.sh)"
}

pre() {
  local json
  json="$(printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g')"
  printf '{"tool_name":"Bash","tool_input":{"command":"%s"}}' "$json" | bash "$T/.claude/hooks/bash-hook.sh" pre
}

@test "a test run piped into another command is blocked with exit 2" {
  local c
  # shellcheck disable=SC2016 # the commands are data for the hook, not run here
  for c in 'tests/run-all.sh | tail -5' 'node_modules/.bin/bats tests/x-test.bats | grep "not ok"' \
           'cd /repo && bash tests/run-all.sh --fast 2>&1 | head' 'PATH=/x:$PATH bats tests/a-test.bats | tee out'; do
    run pre "$c"
    assert_failure 2
    assert_output --partial "directly"
  done
}

@test "test runs that aren't piped, and other piped commands, pass" {
  local c
  for c in 'tests/run-all.sh' 'node_modules/.bin/bats tests/x-test.bats > out.txt 2>&1; echo $?' \
           'grep -c bats tests/x-test.bats | wc -l' 'tests/run-all.sh || echo failed' 'echo "bats | x"'; do
    run pre "$c"
    assert_success
  done
}

@test "in-place shell edits are blocked with exit 2" {
  local c
  for c in "sed -i 's/a/b/' AGENTS.md" "sed -i '' -e 's/a/b/' x.sh" 'cd x && perl -pi -e "s/a/b/" y' 'sed --in-place s/a/b/ f'; do
    run pre "$c"
    assert_failure 2
    assert_output --partial "Edit"
  done
}

@test "sed and perl that don't edit in place pass" {
  local c
  for c in "sed -n '1,5p' AGENTS.md" "sed 's/a/b/' x | sort" 'perl -ne "print" f' 'grep -- "-i" x'; do
    run pre "$c"
    assert_success
  done
}

@test "other tools and unreadable input pass" {
  run bash -c "printf '%s' '{\"tool_name\":\"Edit\",\"tool_input\":{\"file_path\":\"x\"}}' | bash '$T/.claude/hooks/bash-hook.sh' pre"
  assert_success
  run bash -c "printf 'not json' | bash '$T/.claude/hooks/bash-hook.sh' pre"
  assert_success
}
