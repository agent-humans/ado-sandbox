#!/usr/bin/env bats
# Requirement: AGENTS.md "Documentation" (enforcement); decisions 0013, 0015,
# 0021, 0023, 0026 and 0032. scripts/check-docs.sh enforces the docs rules, including:
# progress.md is updated after ANY change in the repository, and the
# append-only history files (session log, failures log, decision records)
# don't count as current docs. It also runs scripts/check-specs.sh on
# docs/specs/, and checks the specs' links (decision 0036, Proposed).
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
  for _ in $(seq 100); do echo "x" >> "$T/AGENTS.md"; done
  update_progress
  run check_docs
  assert_failure
  assert_output --partial "hard limit is 100"
}

@test "AGENTS.md at exactly 100 lines passes" {
  local have
  have=$(wc -l < "$T/AGENTS.md" | tr -d ' ')
  for _ in $(seq $((100 - have))); do echo "x" >> "$T/AGENTS.md"; done
  update_progress
  run check_docs
  assert_success
}

@test "a skill not linked from AGENTS.md fails (decision 0028)" {
  mkdir -p "$T/.claude/skills/hidden"
  printf -- '---\nname: hidden\ndescription: hidden\n---\n\n# Hidden\n' > "$T/.claude/skills/hidden/SKILL.md"
  update_progress
  run check_docs
  assert_failure
  assert_output --partial ".claude/skills/hidden/SKILL.md is not linked from AGENTS.md"
}

@test "a stale term from the repository's list fails in a current doc" {
  echo "Use run-steps.py here." >> "$T/docs/architecture.md"
  update_progress
  run check_docs
  assert_failure
  assert_output --partial "run-steps.py"
}

@test "stale terms are allowed in history: decision records, session log, failures log" {
  echo "We dropped run-steps.py." >> "$T/docs/decisions/0001-first.md"
  echo "- Removed run-steps.py." >> "$T/docs/session-log.md"
  echo "- run-steps.py failed." >> "$T/docs/failures.md"
  update_progress
  run check_docs
  assert_success
}

@test "a doc missing from the AGENTS.md table fails" {
  echo "# Extra" > "$T/docs/extra.md"
  update_progress
  run check_docs
  assert_failure
  assert_output --partial "docs/extra.md is not listed"
}

@test "a broken relative link fails, but links in code are ignored" {
  printf 'See [x](nope.md).\n' >> "$T/docs/architecture.md"
  update_progress
  run check_docs
  assert_failure
  assert_output --partial "nope.md"

  make_docs_repo
  # shellcheck disable=SC2016  # the backticks are Markdown code spans, not shell
  printf '```text\n[x](nope.md)\n```\n\nAnd `[y](gone.md)`.\n' >> "$T/docs/architecture.md"
  update_progress
  run check_docs
  assert_success
}

@test "links in decision records are history: a link to a removed doc is allowed there, not in the index (decision 0036)" {
  printf '\nSee [the old design](../architecture.md).\n' >> "$T/docs/decisions/0001-first.md"
  rm "$T/docs/architecture.md"
  grep -v 'architecture.md' "$T/AGENTS.md" > "$T/AGENTS.md.tmp" && mv "$T/AGENTS.md.tmp" "$T/AGENTS.md"
  update_progress
  run check_docs
  assert_success
  printf 'See [x](../nope.md).\n' >> "$T/docs/decisions/README.md"
  update_progress
  run check_docs
  assert_failure
  assert_output --partial "nope.md"
}

@test "a gap in decision numbering fails" {
  cp "$T/docs/decisions/0001-first.md" "$T/docs/decisions/0003-third.md"
  printf '| [0003](0003-third.md) | Third |\n' >> "$T/docs/decisions/README.md"
  update_progress
  run check_docs
  assert_failure
  assert_output --partial "expected record number 0002"
}

@test "a decision record missing from the index fails" {
  cp "$T/docs/decisions/0001-first.md" "$T/docs/decisions/0002-second.md"
  update_progress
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

# Decision 0032: in a git repository, git decides which files changed;
# modification times only order uncommitted changes against progress.md.

@test "a fresh checkout whose files are newer than progress.md but unchanged passes" {
  commit_all
  find "$T" -type f -not -path "$T/.git/*" -not -path "$T/docs/progress.md" -exec touch -t 202001030000 {} +
  run check_docs
  assert_success
}

@test "the .git file of a git worktree doesn't require a progress update" {
  commit_all
  git -C "$T" worktree add -q "$BATS_TEST_TMPDIR/wt" 2>/dev/null
  touch -t 202001010000 "$BATS_TEST_TMPDIR/wt/docs/progress.md"
  run bash "$BATS_TEST_TMPDIR/wt/scripts/check-docs.sh"
  assert_success
}

@test "an uncommitted change newer than progress.md fails in a git repository" {
  commit_all
  sleep 1; echo "More." >> "$T/docs/architecture.md"
  run check_docs
  assert_failure
  assert_output --partial "docs/progress.md is older than: docs/architecture.md"
}

@test "an uncommitted change fails while progress.md is unchanged, whatever the times" {
  commit_all
  echo "More." >> "$T/docs/architecture.md"
  touch -t 202001010000 "$T/docs/architecture.md"
  run check_docs
  assert_failure
  assert_output --partial "docs/architecture.md"
}

@test "an untracked file fails in a git repository" {
  commit_all
  mkdir -p "$T/scripts" && sleep 1 && echo "# new" > "$T/scripts/new-tool.sh"
  run check_docs
  assert_failure
  assert_output --partial "scripts/new-tool.sh"
}

@test "an uncommitted change followed by a progress update passes" {
  commit_all
  echo "More." >> "$T/docs/architecture.md"
  sleep 1; echo "Updated." >> "$T/docs/progress.md"
  run check_docs
  assert_success
}

@test "a file git ignores doesn't require a progress update" {
  echo "scratch/" > "$T/.gitignore"
  touch -t 202001010000 "$T/.gitignore"
  commit_all
  mkdir -p "$T/scratch" && sleep 1 && echo "x" > "$T/scratch/notes.txt"
  run check_docs
  assert_success
}

@test "a change committed without updating progress.md fails" {
  commit_all
  echo "More." >> "$T/docs/architecture.md"
  commit_all "change without handoff"
  run check_docs
  assert_failure
  assert_output --partial "docs/architecture.md"
}

@test "a change committed together with a progress update passes" {
  commit_all
  echo "More." >> "$T/docs/architecture.md"
  sleep 1; echo "Updated." >> "$T/docs/progress.md"
  commit_all "change with handoff"
  run check_docs
  assert_success
}

@test "a committed change followed by an uncommitted progress update passes" {
  commit_all
  echo "More." >> "$T/docs/architecture.md"
  commit_all "change"
  sleep 1; echo "Updated." >> "$T/docs/progress.md"
  run check_docs
  assert_success
}

# Requirement: decision 0029 (0025 consequences). Files pnpm installs in
# node_modules/ are not repository changes.
@test "installed node_modules files don't require a progress update" {
  mkdir -p "$T/node_modules/.bin" && sleep 1 && echo "x" > "$T/node_modules/.bin/biome"
  run check_docs
  assert_success
}

@test "editing an existing decision record fails once the repository has commits" {
  git -C "$T" init -q && git -C "$T" add -A && git -C "$T" -c user.name=t -c user.email=t@t commit -qm base
  sed_inplace 's/# 0001. First/# 0001. Changed/' "$T/docs/decisions/0001-first.md"
  update_progress
  run check_docs
  assert_failure
  assert_output --partial "append-only"
}

@test "appending to an existing decision record passes" {
  git -C "$T" init -q && git -C "$T" add -A && git -C "$T" -c user.name=t -c user.email=t@t commit -qm base
  echo "- 2026-02-01: Deprecated" >> "$T/docs/decisions/0001-first.md"
  update_progress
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
  sed_inplace 's/First wording./Second wording./' "$T/docs/decisions/0002-draft.md"
  update_progress
  run check_docs
  assert_success
}

@test "accepting a Proposed record while revising its text passes" {
  make_proposed_record
  sed_inplace 's/First wording./Final wording./' "$T/docs/decisions/0002-draft.md"
  echo "- 2026-01-03: Accepted" >> "$T/docs/decisions/0002-draft.md"
  update_progress
  run check_docs
  assert_success
}

@test "editing a record once Accepted is committed fails" {
  make_proposed_record
  echo "- 2026-01-03: Accepted" >> "$T/docs/decisions/0002-draft.md"
  git -C "$T" -c user.name=t -c user.email=t@t commit -qam accept
  sed_inplace 's/First wording./Changed wording./' "$T/docs/decisions/0002-draft.md"
  update_progress
  run check_docs
  assert_failure
  assert_output --partial "append-only"
}

@test "deleting a Proposed decision record fails" {
  make_proposed_record
  rm "$T/docs/decisions/0002-draft.md"
  update_progress
  run check_docs
  assert_failure
  assert_output --partial "0002-draft.md was deleted"
}

@test "a decision record without an explicit status fails" {
  printf '# 0002. Vague\n\nNo status here.\n' > "$T/docs/decisions/0002-vague.md"
  echo "| [0002](0002-vague.md) | Vague |" >> "$T/docs/decisions/README.md"
  update_progress
  run check_docs
  assert_failure
  assert_output --partial "0002-vague.md has no explicit status"
}

@test "a decision record whose last status is unknown fails" {
  printf '# 0002. Odd\n\n## Status history\n\n- 2026-01-02: Proposed\n- 2026-01-03: Maybe\n' > "$T/docs/decisions/0002-odd.md"
  echo "| [0002](0002-odd.md) | Odd |" >> "$T/docs/decisions/README.md"
  update_progress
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
  update_progress
  run check_docs
  assert_success
}

# make_specs: adds a minimal valid docs/specs folder and scripts/check-specs.sh.
make_specs() {
  cp "$REPO_ROOT/scripts/check-specs.sh" "$T/scripts/check-specs.sh"
  mkdir -p "$T/docs/specs"
  printf '# Interfaces\n\n## 1. Shared\n' > "$T/docs/specs/interfaces.md"
  # shellcheck disable=SC2016  # the backticks are Markdown code spans, not shell
  printf '# a\n\nStatus: Draft   Wave: 0   Depends on: -\n\n## Goal\n\nG.\n\n## Scope\n\nS.\n\n## Owns\n\n- `a/*`\n\n## Interface\n\nI.\n\n## Acceptance\n\n1. A.\n\n## Stress cases\n\n1. S.\n\n## Decisions\n\n- none\n\n## Open\n\nNone.\n' > "$T/docs/specs/a.md"
  # shellcheck disable=SC2016  # the backticks are Markdown code spans, not shell
  printf '# Specs\n\n| Spec | Status | Wave | Depends on | Owns |\n| --- | --- | --- | --- | --- |\n| a | Draft | 0 | - | `a/*` |\n' > "$T/docs/specs/README.md"
}

@test "a valid docs/specs folder passes check-docs (decision 0036)" {
  make_specs
  update_progress
  run check_docs
  assert_success
  assert_output --partial "check-specs: OK"
}

@test "a docs/specs problem fails check-docs (decision 0036)" {
  make_specs
  sed_inplace 's/^| a | Draft |/| a | Done |/' "$T/docs/specs/README.md"
  update_progress
  run check_docs
  assert_failure
  assert_output --partial "check-specs"
}

@test "docs/specs without scripts/check-specs.sh fails check-docs" {
  make_specs
  rm "$T/scripts/check-specs.sh"
  update_progress
  run check_docs
  assert_failure
  assert_output --partial "scripts/check-specs.sh"
}

@test "a broken relative link in a spec fails" {
  make_specs
  printf '\nSee [x](nope.md).\n' >> "$T/docs/specs/a.md"
  update_progress
  run check_docs
  assert_failure
  assert_output --partial "nope.md"
}
