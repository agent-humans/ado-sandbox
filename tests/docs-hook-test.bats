#!/usr/bin/env bats
# Requirement: decisions 0015, 0021 and 0033. The docs hook runs check-docs.sh
# after every .md edit and before a turn ends, sends failures back to the
# agent with exit 2, and never blocks twice in a row. Its blocks are process
# checks, not failures to record. There is no progress check any more
# (decision 0033: session.sh check is a Stop hook of its own).
# Covers: .claude/hooks/docs-hook.sh

setup() {
  load helpers/common
  load helpers/docs
  make_docs_repo
}

post() { printf '{"tool_name":"Edit","tool_input":{"file_path":"%s"}}' "$1" | bash "$T/.claude/hooks/docs-hook.sh" post; }
stop() { printf '%s' "$1" | bash "$T/.claude/hooks/docs-hook.sh" stop; }

@test "post ignores files that aren't Markdown" {
  echo "Use run-steps.py" >> "$T/docs/architecture.md"
  run post "$T/scripts/check-docs.sh"
  assert_success
}

@test "post passes after editing a Markdown file in a valid repo" {
  run post "$T/docs/architecture.md"
  assert_success
}

@test "post blocks with exit 2 and the problems when a Markdown edit breaks the docs" {
  echo "Use run-steps.py" >> "$T/docs/architecture.md"
  run post "$T/docs/architecture.md"
  assert_failure 2
  assert_output --partial "run-steps.py"
  assert_output --partial "update-docs"
}

@test "post passes after a plain docs change, with no progress.md (decision 0033)" {
  echo "More." >> "$T/docs/architecture.md"
  run post "$T/docs/architecture.md"
  assert_success
  assert_file_not_exists "$T/docs/progress.md"
}

@test "post understands Windows paths" {
  require_windows
  echo "Use run-steps.py" >> "$T/docs/architecture.md"
  run post "$(win_path "$T/docs/architecture.md" | sed 's/\\/\\\\/g')"
  assert_failure 2
}

@test "stop blocks with exit 2 when the docs are broken" {
  echo "Use run-steps.py" >> "$T/docs/architecture.md"
  run stop '{}'
  assert_failure 2
  assert_output --partial "run-steps.py"
}

@test "stop passes after a plain docs change, with no progress.md (decision 0033)" {
  echo "More." >> "$T/docs/architecture.md"
  run stop '{}'
  assert_success
}

@test "stop passes when the docs are in sync" {
  run stop '{}'
  assert_success
}

@test "stop doesn't block twice in a row" {
  echo "Use run-steps.py" >> "$T/docs/architecture.md"
  run stop '{"stop_hook_active": true}'
  assert_success
}

@test "blocks are not recorded as failed attempts" {
  echo "Use run-steps.py" >> "$T/docs/architecture.md"
  run post "$T/docs/architecture.md"
  assert_failure 2
  assert_dir_not_exists "$T/agent-sessions"
  assert_file_not_exists "$T/docs/failures.md"
}
