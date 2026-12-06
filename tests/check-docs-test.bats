#!/usr/bin/env bats
# Requirement: AGENTS.md "Documentation" (enforcement); decisions 0013, 0015,
# 0021, 0023 and 0026. scripts/check-docs.sh enforces the docs rules, including:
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

@test "AGENTS.md over 100 lines fails (decision 0028)" {
  for i in $(seq 100); do echo "x" >> "$T/AGENTS.md"; done
  touch "$T/docs/progress.md"
  run check_docs
  assert_failure
  assert_output --partial "hard limit is 100"
}

@test "AGENTS.md at exactly 100 lines passes" {
  local have
  have=$(wc -l < "$T/AGENTS.md" | tr -d ' ')
  for i in $(seq $((100 - have))); do echo "x" >> "$T/AGENTS.md"; done
  touch "$T/docs/progress.md"
  run check_docs
  assert_success
}

@test "a skill not linked from AGENTS.md fails (decision 0028)" {
  mkdir -p "$T/.claude/skills/hidden"
  printf -- '---\nname: hidden\ndescription: hidden\n---\n\n# Hidden\n' > "$T/.claude/skills/hidden/SKILL.md"
  touch "$T/docs/progress.md"
  run check_docs
  assert_failure
  assert_output --partial ".claude/skills/hidden/SKILL.md is not linked from AGENTS.md"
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

@test "links in decision records are history: a link to a removed doc is allowed there, not in the index (decision 0031)" {
  printf '\nSee [the old design](../architecture.md).\n' >> "$T/docs/decisions/0001-first.md"
  rm "$T/docs/architecture.md"
  grep -v 'architecture.md' "$T/AGENTS.md" > "$T/AGENTS.md.tmp" && mv "$T/AGENTS.md.tmp" "$T/AGENTS.md"
  touch "$T/docs/progress.md"
  run check_docs
  assert_success
  printf 'See [x](../nope.md).\n' >> "$T/docs/decisions/README.md"
  touch "$T/docs/progress.md"
  run check_docs
  assert_failure
  assert_output --partial "nope.md"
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

@test "installed packages in node_modules don't require a progress update (decision 0030)" {
  mkdir -p "$T/node_modules/bats" && sleep 1 && echo "x" > "$T/node_modules/bats/package.json"
  run check_docs
  assert_success
}

# Decision 0029: in a git repository, "changed" means changed according to
# git (differs from HEAD, or untracked and not ignored), not "has a newer
# timestamp". A fresh clone, checkout or worktree writes files in path order,
# so many come out newer than docs/progress.md without having changed.

commit_docs_repo() {
  git -C "$T" init -q && git -C "$T" add -A && git -C "$T" -c user.name=t -c user.email=t@t commit -qm base
}

@test "files unchanged since the last commit don't require a progress update, whatever their timestamps" {
  commit_docs_repo
  touch "$T/AGENTS.md" "$T/scripts/check-docs.sh" "$T/docs/architecture.md"
  run check_docs
  assert_success
}

@test "a worktree's .git file doesn't require a progress update, with or without commits" {
  git -C "$T" init -q --separate-git-dir "$BATS_TEST_TMPDIR/gitdir"
  assert_file_exists "$T/.git"
  touch "$T/.git"
  run check_docs
  assert_success
  git -C "$T" add -A && git -C "$T" -c user.name=t -c user.email=t@t commit -qm base
  touch "$T/.git"
  run check_docs
  assert_success
}

@test "in a git repository, a committed file changed since the last commit requires a progress update" {
  commit_docs_repo
  echo "More." >> "$T/docs/architecture.md"
  run check_docs
  assert_failure
  assert_output --partial "docs/progress.md is older than: docs/architecture.md"
  sleep 1 && touch "$T/docs/progress.md"
  run check_docs
  assert_success
}

@test "in a git repository, a new untracked file requires a progress update, but a git-ignored file doesn't" {
  printf 'node_modules/\n' > "$T/.gitignore"
  commit_docs_repo
  mkdir -p "$T/node_modules/bats" && echo "x" > "$T/node_modules/bats/package.json"
  echo "# new" > "$T/scripts/new-tool.sh"
  run check_docs
  assert_failure
  assert_output --partial "scripts/new-tool.sh"
  refute_output --partial "node_modules"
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

# Decision 0026: Proposed records are drafts; decided records are append-only.

# make_proposed_record: adds 0002-draft.md with status Proposed, indexes it,
# and commits the repository.
make_proposed_record() {
  printf '# 0002. Draft\n\nFirst wording.\n\n## Status history\n\n- 2026-01-02: Proposed\n' > "$T/docs/decisions/0002-draft.md"
  echo "| [0002](0002-draft.md) | Draft |" >> "$T/docs/decisions/README.md"
  git -C "$T" init -q && git -C "$T" add -A && git -C "$T" -c user.name=t -c user.email=t@t commit -qm base
}

@test "editing a committed Proposed decision record passes" {
  make_proposed_record
  sed -i 's/First wording./Second wording./' "$T/docs/decisions/0002-draft.md"
  touch "$T/docs/progress.md"
  run check_docs
  assert_success
}

@test "accepting a Proposed record while revising its text passes" {
  make_proposed_record
  sed -i 's/First wording./Final wording./' "$T/docs/decisions/0002-draft.md"
  echo "- 2026-01-03: Accepted" >> "$T/docs/decisions/0002-draft.md"
  touch "$T/docs/progress.md"
  run check_docs
  assert_success
}

@test "editing a record once Accepted is committed fails" {
  make_proposed_record
  echo "- 2026-01-03: Accepted" >> "$T/docs/decisions/0002-draft.md"
  git -C "$T" -c user.name=t -c user.email=t@t commit -qam accept
  sed -i 's/First wording./Changed wording./' "$T/docs/decisions/0002-draft.md"
  touch "$T/docs/progress.md"
  run check_docs
  assert_failure
  assert_output --partial "append-only"
}

@test "deleting a Proposed decision record fails" {
  make_proposed_record
  rm "$T/docs/decisions/0002-draft.md"
  touch "$T/docs/progress.md"
  run check_docs
  assert_failure
  assert_output --partial "0002-draft.md was deleted"
}

@test "a decision record without an explicit status fails" {
  printf '# 0002. Vague\n\nNo status here.\n' > "$T/docs/decisions/0002-vague.md"
  echo "| [0002](0002-vague.md) | Vague |" >> "$T/docs/decisions/README.md"
  touch "$T/docs/progress.md"
  run check_docs
  assert_failure
  assert_output --partial "0002-vague.md has no explicit status"
}

@test "a decision record whose last status is unknown fails" {
  printf '# 0002. Odd\n\n## Status history\n\n- 2026-01-02: Proposed\n- 2026-01-03: Maybe\n' > "$T/docs/decisions/0002-odd.md"
  echo "| [0002](0002-odd.md) | Odd |" >> "$T/docs/decisions/README.md"
  touch "$T/docs/progress.md"
  run check_docs
  assert_failure
  assert_output --partial "0002-odd.md has no explicit status"
}

@test "every status in the lifecycle counts as explicit" {
  local s n=2
  for s in "Proposed" "Accepted" "Rejected" "Deprecated" "Superseded by [0001](0001-first.md)"; do
    printf '# %04d. S\n\n## Status history\n\n- 2026-01-02: Proposed\n- 2026-01-03: %s\n' "$n" "$s" > "$T/docs/decisions/$(printf '%04d' "$n")-s.md"
    echo "| [$(printf '%04d' "$n")]($(printf '%04d' "$n")-s.md) | S |" >> "$T/docs/decisions/README.md"
    n=$((n + 1))
  done
  touch "$T/docs/progress.md"
  run check_docs
  assert_success
}

# Decision 0031: the session log and failures log are append-only, enforced
# instead of stated in prose.

@test "changing or removing a line of the session log or failures log fails" {
  commit_docs_repo
  local f
  for f in docs/session-log.md docs/failures.md; do
    git -C "$T" checkout -q -- .
    printf '# Rewritten\n' > "$T/$f"
    touch "$T/docs/progress.md"
    run check_docs
    assert_failure
    assert_output --partial "$f"
    assert_output --partial "append-only"
  done
}

@test "appending to the session log or failures log passes" {
  commit_docs_repo
  echo "- Day 2." >> "$T/docs/session-log.md"
  echo "- 2026-01-02 · x · y" >> "$T/docs/failures.md"
  touch "$T/docs/progress.md"
  run check_docs
  assert_success
}
