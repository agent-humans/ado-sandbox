#!/usr/bin/env bats
# Requirement: AGENTS.md "Documentation" (enforcement); decisions 0013, 0015,
# 0021 and 0023. scripts/check-docs.sh enforces the docs rules, including:
# progress.md is updated after ANY change in the repository, and the
# append-only history files (session log, failures log, decision records)
# don't count as current docs.
# Covers: scripts/check-docs.sh scripts/docs-stale-terms.txt

setup() {
  load helpers/common
  load helpers/docs
  make_docs_repo
}

@test "a minimal valid repository passes" {
  run check_docs
  assert_success
  assert_output --partial "check-docs: OK"
}

@test "AGENTS.md over 500 lines fails" {
  for i in $(seq 500); do echo "x" >> "$T/AGENTS.md"; done
  touch "$T/docs/progress.md"
  run check_docs
  assert_failure
  assert_output --partial "hard limit is 500"
}

@test "a stale term from the repository's list fails in a current doc" {
  echo "Use run-steps.py here." >> "$T/docs/architecture.md"
  touch "$T/docs/progress.md"
  run check_docs
  assert_failure
  assert_output --partial "run-steps.py"
}

@test "stale terms are allowed in history: decision records, session log, failures log" {
  echo "We dropped run-steps.py." >> "$T/docs/decisions/0001-first.md"
  echo "- Removed run-steps.py." >> "$T/docs/session-log.md"
  echo "- run-steps.py failed." >> "$T/docs/failures.md"
  touch "$T/docs/progress.md"
  run check_docs
  assert_success
}

@test "a doc missing from the AGENTS.md table fails" {
  echo "# Extra" > "$T/docs/extra.md"
  touch "$T/docs/progress.md"
  run check_docs
  assert_failure
  assert_output --partial "docs/extra.md is not listed"
}

@test "a broken relative link fails, but links in code are ignored" {
  printf 'See [x](nope.md).\n' >> "$T/docs/architecture.md"
  touch "$T/docs/progress.md"
  run check_docs
  assert_failure
  assert_output --partial "nope.md"

  make_docs_repo
  printf '```text\n[x](nope.md)\n```\n\nAnd `[y](gone.md)`.\n' >> "$T/docs/architecture.md"
  touch "$T/docs/progress.md"
  run check_docs
  assert_success
}

@test "a gap in decision numbering fails" {
  cp "$T/docs/decisions/0001-first.md" "$T/docs/decisions/0003-third.md"
  printf '| [0003](0003-third.md) | Third |\n' >> "$T/docs/decisions/README.md"
  touch "$T/docs/progress.md"
  run check_docs
  assert_failure
  assert_output --partial "expected record number 0002"
}

@test "a decision record missing from the index fails" {
  cp "$T/docs/decisions/0001-first.md" "$T/docs/decisions/0002-second.md"
  touch "$T/docs/progress.md"
  run check_docs
  assert_failure
  assert_output --partial "0002-second.md is not in the index"
}

@test "progress.md older than a changed doc fails; --no-progress skips the check" {
  sleep 1; echo "More." >> "$T/docs/architecture.md"
  run check_docs
  assert_failure
  assert_output --partial "docs/progress.md is older than"
  run check_docs --no-progress
  assert_success
}

@test "progress.md older than a changed script fails (any change counts)" {
  mkdir -p "$T/scripts" && sleep 1 && echo "# new" > "$T/scripts/new-tool.sh"
  run check_docs
  assert_failure
  assert_output --partial "scripts/new-tool.sh"
}

@test "progress.md older than changed settings or tests fails" {
  mkdir -p "$T/tests" && sleep 1
  echo '{}' > "$T/.claude/settings.json"
  echo "# t" > "$T/tests/new-test.bats"
  run check_docs
  assert_failure
  assert_output --partial ".claude/settings.json"
  assert_output --partial "tests/new-test.bats"
}

@test "appending to the session log or failures log doesn't require a progress update" {
  sleep 1
  echo "- Did more." >> "$T/docs/session-log.md"
  echo "- 2026-01-01 00:00Z · x · y" >> "$T/docs/failures.md"
  run check_docs
  assert_success
}

@test "vendored files don't require a progress update" {
  mkdir -p "$T/vendor/bats" && sleep 1 && echo "x" > "$T/vendor/bats/VERSIONS"
  run check_docs
  assert_success
}

@test "editing an existing decision record fails once the repository has commits" {
  git -C "$T" init -q && git -C "$T" add -A && git -C "$T" -c user.name=t -c user.email=t@t commit -qm base
  sed -i 's/# 0001. First/# 0001. Changed/' "$T/docs/decisions/0001-first.md"
  touch "$T/docs/progress.md"
  run check_docs
  assert_failure
  assert_output --partial "append-only"
}

@test "appending to an existing decision record passes" {
  git -C "$T" init -q && git -C "$T" add -A && git -C "$T" -c user.name=t -c user.email=t@t commit -qm base
  echo "- 2026-02-01: Deprecated" >> "$T/docs/decisions/0001-first.md"
  touch "$T/docs/progress.md"
  run check_docs
  assert_success
}
