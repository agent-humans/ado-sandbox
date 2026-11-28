#!/usr/bin/env bats
# Requirement: decisions 0015 and 0021. The docs hook runs check-docs.sh after
# every .md edit (without the progress check) and before a turn ends (with it),
# sends failures back to the agent with exit 2, and never blocks twice in a
# row. Its blocks are process checks, not failures to record.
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

@test "post doesn't require a progress update yet" {
  sleep 1; echo "More." >> "$T/docs/architecture.md"
  run post "$T/docs/architecture.md"
  assert_success
}

@test "post understands Windows paths" {
  require_windows
  echo "Use run-steps.py" >> "$T/docs/architecture.md"
  run post "$(win_path "$T/docs/architecture.md" | sed 's/\\/\\\\/g')"
  assert_failure 2
}

@test "stop blocks with exit 2 when progress.md is stale" {
  sleep 1; echo "More." >> "$T/docs/architecture.md"
  run stop '{}'
  assert_failure 2
  assert_output --partial "docs/progress.md is older than"
}

@test "stop passes when the docs are in sync" {
  run stop '{}'
  assert_success
}

@test "stop doesn't block twice in a row" {
  sleep 1; echo "More." >> "$T/docs/architecture.md"
  run stop '{"stop_hook_active": true}'
  assert_success
}

@test "blocks are not recorded in docs/failures.md" {
  echo "Use run-steps.py" >> "$T/docs/architecture.md"
  run post "$T/docs/architecture.md"
  run grep -cE '^- [0-9]{4}-' "$T/docs/failures.md"
  assert_output 0
}
