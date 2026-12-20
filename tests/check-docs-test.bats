#!/usr/bin/env bats
# Requirement: AGENTS.md "Documentation" (enforcement); decisions 0013, 0015,
# 0023, 0026, 0033 and 0055. scripts/check-docs.sh enforces the docs rules.
# Decision 0033 replaced its progress check with scripts/session.sh check (a
# Stop hook of its own), and retired docs/progress.md, docs/session-log.md and
# docs/failures.md. Decision 0055: new decision records are named by date and
# slug, and the generated tables must be current (scripts/gen-registries.sh
# --check). It also runs scripts/check-specs.sh on docs/specs/, and checks the
# specs' links (decision 0054). Test names starting with A<n> or S<n> are the
# shared-files spec's Acceptance and Stress items.
# Covers: scripts/check-docs.sh scripts/docs-stale-terms.txt

setup() {
  load helpers/common
  load helpers/docs
  make_docs_repo
}

# add_record <file name> <date> [status]: writes a decision record.
add_record() {
  local name="$1" date="$2" status="${3:-Accepted}"
  printf '# %s\n\n- **Date:** %s\n- **Area:** docs\n\n## Status history\n\n- %s: %s\n' \
    "${name%.md}" "$date" "$date" "$status" > "$T/docs/decisions/$name"
  printf '| [%s](%s) | %s |\n' "${name%.md}" "$name" "${name%.md}" >> "$T/docs/decisions/README.md"
}

@test "a minimal valid repository passes" {
  run check_docs
  assert_success
  assert_output --partial "check-docs: OK"
}

@test "AGENTS.md over 100 lines fails (decision 0028)" {
  for _ in $(seq 100); do echo "x" >> "$T/AGENTS.md"; done
  run check_docs
  assert_failure
  assert_output --partial "hard limit is 100"
}

@test "AGENTS.md at exactly 100 lines passes" {
  local have
  have=$(wc -l < "$T/AGENTS.md" | tr -d ' ')
  for _ in $(seq $((100 - have))); do echo "x" >> "$T/AGENTS.md"; done
  run check_docs
  assert_success
}

@test "a skill not linked from AGENTS.md fails (decision 0028)" {
  mkdir -p "$T/.claude/skills/hidden"
  printf -- '---\nname: hidden\ndescription: hidden\n---\n\n# Hidden\n' > "$T/.claude/skills/hidden/SKILL.md"
  run check_docs
  assert_failure
  assert_output --partial ".claude/skills/hidden/SKILL.md is not linked from AGENTS.md"
}

@test "a stale term from the repository's list fails in a current doc" {
  echo "Use run-steps.py here." >> "$T/docs/architecture.md"
  run check_docs
  assert_failure
  assert_output --partial "run-steps.py"
}

@test "stale terms are allowed in history: decision records and session files" {
  echo "We dropped run-steps.py." >> "$T/docs/decisions/0001-first.md"
  mkdir -p "$T/agent-sessions/2026/01"
  printf -- '---\nbranch: x\n---\n\n## Done\n\n- Removed run-steps.py.\n' > "$T/agent-sessions/2026/01/2026-01-01T000000Z--x--y.md"
  printf '\nSessions: agent-sessions/\n' >> "$T/AGENTS.md"
  run check_docs
  assert_success
}

@test "a stale term fails in an issue or an awaiting item (decision 0033)" {
  mkdir -p "$T/docs/issues" "$T/docs/awaiting"
  printf '# Issue\n\nSee [AGENTS.md](../../AGENTS.md).\n' > "$T/docs/issues/an-issue.md"
  printf '# Question\n\nUse run-steps.py?\n' > "$T/docs/awaiting/a-question.md"
  printf '\n[docs/issues/](docs/issues/) [docs/awaiting/](docs/awaiting/)\n' >> "$T/AGENTS.md"
  run check_docs
  assert_failure
  assert_output --partial "docs/awaiting/a-question.md mentions 'run-steps.py'"
  refute_output --partial "docs/issues/an-issue.md"
}

@test "issue and awaiting folders not listed in AGENTS.md fail (decision 0033)" {
  mkdir -p "$T/docs/issues" "$T/docs/awaiting"
  printf '# Issue\n' > "$T/docs/issues/an-issue.md"
  printf '# Question\n' > "$T/docs/awaiting/a-question.md"
  run check_docs
  assert_failure
  assert_output --partial "docs/issues/ is not listed"
  assert_output --partial "docs/awaiting/ is not listed"
}

@test "a doc missing from the AGENTS.md table fails" {
  echo "# Extra" > "$T/docs/extra.md"
  run check_docs
  assert_failure
  assert_output --partial "docs/extra.md is not listed"
}

@test "a broken relative link fails, but links in code are ignored" {
  printf 'See [x](nope.md).\n' >> "$T/docs/architecture.md"
  run check_docs
  assert_failure
  assert_output --partial "nope.md"

  make_docs_repo
  # shellcheck disable=SC2016  # the backticks are Markdown code spans, not shell
  printf '```text\n[x](nope.md)\n```\n\nAnd `[y](gone.md)`.\n' >> "$T/docs/architecture.md"
  run check_docs
  assert_success
}

@test "links in decision records are history: a link to a removed doc is allowed there, not in the index (decision 0036)" {
  printf '\nSee [the old design](../architecture.md).\n' >> "$T/docs/decisions/0001-first.md"
  rm "$T/docs/architecture.md"
  grep -v 'architecture.md' "$T/AGENTS.md" > "$T/AGENTS.md.tmp" && mv "$T/AGENTS.md.tmp" "$T/AGENTS.md"
  run check_docs
  assert_success
  printf 'See [x](../nope.md).\n' >> "$T/docs/decisions/README.md"
  run check_docs
  assert_failure
  assert_output --partial "nope.md"
}

@test "a gap in decision numbering fails" {
  cp "$T/docs/decisions/0001-first.md" "$T/docs/decisions/0003-third.md"
  printf '| [0003](0003-third.md) | Third |\n' >> "$T/docs/decisions/README.md"
  run check_docs
  assert_failure
  assert_output --partial "expected record number 0002"
}

@test "a decision record missing from the index fails" {
  cp "$T/docs/decisions/0001-first.md" "$T/docs/decisions/0002-second.md"
  run check_docs
  assert_failure
  assert_output --partial "0002-second.md is not in the index"
}

# --- Decision 0033: no progress check -----------------------------------------

@test "A9: check-docs has no progress check and passes in a repository with no docs/progress.md" {
  assert_file_not_exists "$T/docs/progress.md"
  commit_all
  sleep 1; echo "More." >> "$T/docs/architecture.md"
  mkdir -p "$T/scripts" && echo "# new" > "$T/scripts/new-tool.sh"
  run check_docs
  assert_success
  commit_all "change without any handoff file"
  run check_docs
  assert_success
  run grep -n 'progress' "$T/scripts/check-docs.sh"
  assert_failure
}

@test "A9: the old --no-progress option is gone" {
  run check_docs --no-progress
  assert_failure 2
  assert_output --partial "usage"
}

# --- Decision 0055: dated decision records ------------------------------------

@test "A14: check-docs accepts a dated record name" {
  add_record 2026-12-20-proxy-per-run.md 2026-12-20
  run check_docs
  assert_success
}

@test "A14: a dated record missing from the index fails" {
  add_record 2026-12-20-proxy-per-run.md 2026-12-20
  grep -v 'proxy-per-run' "$T/docs/decisions/README.md" > "$T/r.tmp" && mv "$T/r.tmp" "$T/docs/decisions/README.md"
  run check_docs
  assert_failure
  assert_output --partial "2026-12-20-proxy-per-run.md is not in the index"
}

@test "A14: a new numbered record after the last existing number fails" {
  printf '\nNumbered records end at 0001.\n' >> "$T/docs/decisions/README.md"
  run check_docs
  assert_success
  add_record 0002-second.md 2026-01-02
  run check_docs
  assert_failure
  assert_output --partial "0002-second.md"
  assert_output --partial "YYYY-MM-DD-<slug>.md"
}

@test "A14: a duplicate date-and-slug name fails" {
  add_record 2026-12-20-proxy-per-run.md 2026-12-20
  add_record 2026-12-21-proxy-per-run.md 2026-12-21
  run check_docs
  assert_failure
  assert_output --partial "proxy-per-run"
  assert_output --partial "duplicate"
}

@test "A14: a record whose file date differs from its Date: line fails" {
  add_record 2026-12-20-proxy-per-run.md 2026-12-21
  run check_docs
  assert_failure
  assert_output --partial "2026-12-20-proxy-per-run.md"
  assert_output --partial "Date"
}

@test "A14: a dated record name that isn't a lowercase slug fails" {
  add_record 2026-12-20-Proxy_Per_Run.md 2026-12-20
  run check_docs
  assert_failure
  assert_output --partial "YYYY-MM-DD-<slug>.md"
}

@test "A14: a dated record without an explicit status fails" {
  printf '# Vague\n\n- **Date:** 2026-12-20\n' > "$T/docs/decisions/2026-12-20-vague.md"
  echo "| [vague](2026-12-20-vague.md) | Vague |" >> "$T/docs/decisions/README.md"
  run check_docs
  assert_failure
  assert_output --partial "2026-12-20-vague.md has no explicit status"
}

@test "editing a committed dated record once Accepted fails (decision 0026)" {
  add_record 2026-12-20-proxy-per-run.md 2026-12-20
  commit_all
  sed_inplace 's/^# .*/# Changed/' "$T/docs/decisions/2026-12-20-proxy-per-run.md"
  run check_docs
  assert_failure
  assert_output --partial "append-only"
}

# --- Decision 0026: decided records are append-only ---------------------------

@test "editing an existing decision record fails once the repository has commits" {
  commit_all
  sed_inplace 's/# 0001. First/# 0001. Changed/' "$T/docs/decisions/0001-first.md"
  run check_docs
  assert_failure
  assert_output --partial "append-only"
}

@test "the record template isn't a record: editing it passes (decision 0055 changed it)" {
  printf '# NNNN. Title\n\n- **Date:** YYYY-MM-DD\n\n## Status history\n\n- YYYY-MM-DD: Proposed\n' > "$T/docs/decisions/0000-template.md"
  commit_all
  sed_inplace 's/# NNNN. Title/# Title/' "$T/docs/decisions/0000-template.md"
  run check_docs
  assert_success
}

@test "appending to an existing decision record passes" {
  commit_all
  echo "- 2026-02-01: Deprecated" >> "$T/docs/decisions/0001-first.md"
  run check_docs
  assert_success
}

# make_proposed_record: adds 0002-draft.md with status Proposed, indexes it,
# and commits the repository.
make_proposed_record() {
  printf '# 0002. Draft\n\nFirst wording.\n\n## Status history\n\n- 2026-01-02: Proposed\n' > "$T/docs/decisions/0002-draft.md"
  echo "| [0002](0002-draft.md) | Draft |" >> "$T/docs/decisions/README.md"
  commit_all
}

@test "editing a committed Proposed decision record passes" {
  make_proposed_record
  sed_inplace 's/First wording./Second wording./' "$T/docs/decisions/0002-draft.md"
  run check_docs
  assert_success
}

@test "accepting a Proposed record while revising its text passes" {
  make_proposed_record
  sed_inplace 's/First wording./Final wording./' "$T/docs/decisions/0002-draft.md"
  echo "- 2026-01-03: Accepted" >> "$T/docs/decisions/0002-draft.md"
  run check_docs
  assert_success
}

@test "editing a record once Accepted is committed fails" {
  make_proposed_record
  echo "- 2026-01-03: Accepted" >> "$T/docs/decisions/0002-draft.md"
  git -C "$T" -c user.name=t -c user.email=t@t commit -qam accept
  sed_inplace 's/First wording./Changed wording./' "$T/docs/decisions/0002-draft.md"
  run check_docs
  assert_failure
  assert_output --partial "append-only"
}

@test "deleting a Proposed decision record fails" {
  make_proposed_record
  rm "$T/docs/decisions/0002-draft.md"
  run check_docs
  assert_failure
  assert_output --partial "0002-draft.md was deleted"
}

@test "a decision record without an explicit status fails" {
  printf '# 0002. Vague\n\nNo status here.\n' > "$T/docs/decisions/0002-vague.md"
  echo "| [0002](0002-vague.md) | Vague |" >> "$T/docs/decisions/README.md"
  run check_docs
  assert_failure
  assert_output --partial "0002-vague.md has no explicit status"
}

@test "a decision record whose last status is unknown fails" {
  printf '# 0002. Odd\n\n## Status history\n\n- 2026-01-02: Proposed\n- 2026-01-03: Maybe\n' > "$T/docs/decisions/0002-odd.md"
  echo "| [0002](0002-odd.md) | Odd |" >> "$T/docs/decisions/README.md"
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
  run check_docs
  assert_success
}

# --- Decision 0054: build specs -----------------------------------------------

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

@test "a valid docs/specs folder passes check-docs (decision 0054)" {
  make_specs
  run check_docs
  assert_success
  assert_output --partial "check-specs: OK"
}

@test "a docs/specs problem fails check-docs (decision 0054)" {
  make_specs
  sed_inplace 's/^| a | Draft |/| a | Done |/' "$T/docs/specs/README.md"
  run check_docs
  assert_failure
  assert_output --partial "check-specs"
}

@test "docs/specs without scripts/check-specs.sh fails check-docs" {
  make_specs
  rm "$T/scripts/check-specs.sh"
  run check_docs
  assert_failure
  assert_output --partial "scripts/check-specs.sh"
}

@test "a broken relative link in a spec fails" {
  make_specs
  printf '\nSee [x](nope.md).\n' >> "$T/docs/specs/a.md"
  run check_docs
  assert_failure
  assert_output --partial "nope.md"
}
