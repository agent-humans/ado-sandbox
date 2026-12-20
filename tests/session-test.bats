#!/usr/bin/env bats
# Requirement: decision 0033 (one file per session, no file every session
# edits) and the shared-files spec (docs/specs/shared-files.md). Test names
# start with the spec item they test: A<n> for Acceptance, S<n> for Stress
# cases. scripts/session.sh new|recent|check|head.
# Covers: scripts/session.sh

setup() {
  load helpers/common
  T="$(make_repo scripts/session.sh)"
  mkdir -p "$T/docs/awaiting" "$T/docs/issues"
  printf 'node_modules/\n' > "$T/.gitignore"
  git -C "$T" init -q -b main
  commit_all base
  export CI_SANDBOX_SESSION_ID=sess-1
}

session() { bash "$T/scripts/session.sh" "$@"; }

# commit_all <message>: commits everything in $T.
commit_all() {
  git -C "$T" add -A
  git -C "$T" -c user.name=t -c user.email=t@t commit -qm "$1"
}

# on_branch <name>: creates and checks out a branch from the current commit.
on_branch() { git -C "$T" checkout -q -b "$1"; }

# fill_in <file>: replaces the template's placeholders, as a session does
# before it hands off.
fill_in() {
  awk '/^<!-- fill in/ { next } { print } /^## / { print ""; print "Written." }' "$1" > "$1.tmp" && mv "$1.tmp" "$1"
}

# write_session <path> <branch>: writes a filled-in session file by hand.
write_session() {
  mkdir -p "$(dirname "$1")"
  cat > "$1" <<EOF
---
branch: $2
worktree: wt
base: 0000000
head: 0000000
agent: test
machine: test
status: handoff
decisions: []
session: x
---

## Goal

Test.

## Done

Things.

## Verified and not verified

All.

## Failed attempts

- 2026-01-02 00:00Z · req · tried a thing

## Learned

Nothing.

## Handoff

Pick up the next step.

## Shell writes

None.
EOF
}

# --- new ---------------------------------------------------------------------

@test "A1: new creates a file at the 0033 path with the frontmatter and sections" {
  on_branch feature
  run session new
  assert_success
  local path="$output"
  [[ "$path" =~ ^agent-sessions/[0-9]{4}/[0-9]{2}/[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{6}Z--feature--sess-1\.md$ ]]
  assert_file_exists "$T/$path"
  local key
  for key in branch worktree base head agent machine status decisions; do
    run grep -E "^$key:" "$T/$path"
    assert_success
  done
  run grep -E '^branch: feature$' "$T/$path"
  assert_success
  run grep -E "^head: $(git -C "$T" rev-parse HEAD)$" "$T/$path"
  assert_success
  local section
  for section in "Goal" "Done" "Verified and not verified" "Failed attempts" "Learned" "Handoff" "Shell writes"; do
    run grep -xF "## $section" "$T/$path"
    assert_success
  done
}

@test "new refuses while the branch has an uncommitted file for this session id" {
  on_branch feature
  run session new
  assert_success
  run session new
  assert_failure 1
  assert_output --partial "already"
}

@test "S1: a branch name with / gives a valid session file name" {
  on_branch aka5h2017/specs
  run session new
  assert_success
  [[ "$output" =~ ^agent-sessions/[0-9]{4}/[0-9]{2}/[^/]+--aka5h2017-specs--sess-1\.md$ ]]
  assert_file_exists "$T/$output"
  run grep -E '^branch: aka5h2017/specs$' "$T/$output"
  assert_success
}

@test "S4: two sessions on the same branch in the same minute get different file names" {
  on_branch feature
  local a b
  a="$(CI_SANDBOX_SESSION_ID=one session new)"
  b="$(CI_SANDBOX_SESSION_ID=two session new)"
  [[ -n "$a" && -n "$b" && "$a" != "$b" ]]
  # Without any session id, two runs still differ.
  a="$(CI_SANDBOX_SESSION_ID='' CLAUDE_CODE_SESSION_ID='' session new)"
  b="$(CI_SANDBOX_SESSION_ID='' CLAUDE_CODE_SESSION_ID='' session new)"
  [[ -n "$a" && -n "$b" && "$a" != "$b" ]]
}

@test "S6: every command works in a worktree, whose .git is a file" {
  git -C "$T" worktree add -q -b wt-branch "$BATS_TEST_TMPDIR/wt" 2>/dev/null
  local W="$BATS_TEST_TMPDIR/wt"
  [[ -f "$W/.git" ]]
  run bash "$W/scripts/session.sh" new
  assert_success
  local path="$output"
  assert_file_exists "$W/$path"
  run grep -E '^branch: wt-branch$' "$W/$path"
  assert_success
  run bash "$W/scripts/session.sh" recent
  assert_success
  echo "change" > "$W/work.txt"
  git -C "$W" add work.txt && git -C "$W" -c user.name=t -c user.email=t@t commit -qm work
  fill_in "$W/$path"
  run bash "$W/scripts/session.sh" head
  assert_success
  run bash "$W/scripts/session.sh" check
  assert_success
}

@test "usage errors exit 2" {
  run session
  assert_failure 2
  run session bogus
  assert_failure 2
  run session recent --branch
  assert_failure 2
}

# --- recent ------------------------------------------------------------------

@test "A2: recent lists a session file committed only on another local branch" {
  on_branch other
  local path
  path="$(session new)"
  fill_in "$T/$path"
  commit_all "other session"
  git -C "$T" checkout -q main
  run session recent
  assert_success
  assert_output --partial "$path"
  assert_output --partial "other"
}

@test "recent --branch shows only that branch's handoffs" {
  on_branch one
  local p1 p2
  p1="$(CI_SANDBOX_SESSION_ID=s-one session new)"; commit_all one
  git -C "$T" checkout -q main
  on_branch two
  p2="$(CI_SANDBOX_SESSION_ID=s-two session new)"; commit_all two
  run session recent --branch one
  assert_success
  assert_output --partial "$p1"
  refute_output --partial "$p2"
}

@test "recent lists handoffs newest first" {
  mkdir -p "$T/agent-sessions/2026/01"
  write_session "$T/agent-sessions/2026/01/2026-01-01T000000Z--a--old.md" a
  write_session "$T/agent-sessions/2026/01/2026-01-02T000000Z--a--new.md" a
  commit_all sessions
  run session recent
  assert_success
  local new_line old_line
  new_line="$(printf '%s\n' "$output" | grep -n -- '--new.md' | cut -d: -f1)"
  old_line="$(printf '%s\n' "$output" | grep -n -- '--old.md' | cut -d: -f1)"
  (( new_line < old_line ))
}

@test "recent shows the handoff and failed attempts of the latest sessions" {
  mkdir -p "$T/agent-sessions/2026/01"
  write_session "$T/agent-sessions/2026/01/2026-01-02T000000Z--a--x.md" a
  commit_all sessions
  run session recent
  assert_success
  assert_output --partial "Pick up the next step."
  assert_output --partial "tried a thing"
}

@test "A3: recent lists each awaiting and issue file by its title" {
  printf '# Which folder is the workspace?\n\nDetails.\n' > "$T/docs/awaiting/workspace-folder.md"
  printf '# Hooks check only the starting folder\n\nDetails.\n' > "$T/docs/issues/hooks-starting-folder.md"
  run session recent
  assert_success
  assert_output --partial "Which folder is the workspace?"
  assert_output --partial "docs/awaiting/workspace-folder.md"
  assert_output --partial "Hooks check only the starting folder"
  assert_output --partial "docs/issues/hooks-starting-folder.md"
}

@test "S3: recent with no session files anywhere prints 'no sessions yet' and exits 0" {
  run session recent
  assert_success
  assert_output --partial "no sessions yet"
}

@test "S7: CRLF line endings in a session file's frontmatter still parse" {
  mkdir -p "$T/agent-sessions/2026/01"
  write_session "$T/agent-sessions/2026/01/2026-01-02T000000Z--crlf--x.md" crlf-branch
  sed_inplace 's/$/\r/' "$T/agent-sessions/2026/01/2026-01-02T000000Z--crlf--x.md"
  commit_all crlf
  run session recent
  assert_success
  assert_output --partial "crlf-branch"
  refute_output --partial $'\r'
}

# --- check -------------------------------------------------------------------

@test "check passes on a branch with no changes compared with main" {
  on_branch quiet
  run session check
  assert_success
}

@test "A4: check fails on a branch that changes a file without adding a session file" {
  on_branch feature
  echo "change" > "$T/work.txt"
  commit_all work
  run session check
  assert_failure 1
  assert_output --partial "session file"
  assert_output --partial "work.txt"
}

@test "A4: an uncommitted change without a session file also fails check" {
  on_branch feature
  echo "change" > "$T/work.txt"
  run session check
  assert_failure 1
}

@test "A5: check passes when the branch adds a filled-in session file whose head matches" {
  on_branch feature
  local path
  path="$(session new)"
  echo "change" > "$T/work.txt"
  git -C "$T" add work.txt && git -C "$T" -c user.name=t -c user.email=t@t commit -qm work
  fill_in "$T/$path"
  session head
  commit_all "session file"
  run session check
  assert_success
}

@test "check fails while the session file is not filled in" {
  on_branch feature
  local path
  path="$(session new)"
  echo "change" > "$T/work.txt"
  git -C "$T" add work.txt && git -C "$T" -c user.name=t -c user.email=t@t commit -qm work
  session head
  run session check
  assert_failure 1
  assert_output --partial "fill"
}

@test "A6: check fails when the session file's head doesn't match the branch" {
  on_branch feature
  local path
  path="$(session new)"
  fill_in "$T/$path"
  echo "change" > "$T/work.txt"
  commit_all "work and session file, head left at the base"
  echo "more" >> "$T/work.txt"
  commit_all "more work"
  run session check
  assert_failure 1
  assert_output --partial "head"
  assert_output --partial "session.sh head"
}

@test "A6: uncommitted work after head fails check, and the message says what to do" {
  on_branch feature
  local path
  path="$(session new)"
  fill_in "$T/$path"
  commit_all "session"
  echo "uncommitted" > "$T/work.txt"
  run session check
  assert_failure 1
  assert_output --partial "work.txt"
  assert_output --partial "Commit the work"
}

@test "S5: a session file edited after another session committed it fails check" {
  mkdir -p "$T/agent-sessions/2026/01"
  write_session "$T/agent-sessions/2026/01/2026-01-02T000000Z--old--other.md" old
  commit_all "merged session"
  on_branch feature
  local path
  path="$(session new)"
  echo "rewritten" >> "$T/agent-sessions/2026/01/2026-01-02T000000Z--old--other.md"
  fill_in "$T/$path"
  commit_all "edit someone else's session file"
  session head
  commit_all "head"
  run session check
  assert_failure 1
  assert_output --partial "2026-01-02T000000Z--old--other.md"
}

@test "S2: check in a detached HEAD fails with a clear message" {
  git -C "$T" checkout -q --detach
  run session check
  assert_failure 1
  assert_output --partial "detached"
  refute_output --partial "line "
}

@test "S2: check in a repository with no main fails with a clear message" {
  git -C "$T" branch -q -m main trunk
  run session check
  assert_failure 1
  assert_output --partial "main"
  refute_output --partial "line "
}

@test "check --hook stop blocks with exit 2, and never twice in a row" {
  on_branch feature
  echo "change" > "$T/work.txt"
  run bash -c "echo '{}' | bash '$T/scripts/session.sh' check --hook stop"
  assert_failure 2
  run bash -c "echo '{\"stop_hook_active\": true}' | bash '$T/scripts/session.sh' check --hook stop"
  assert_success
}

# --- the migration, in the real repository --------------------------------------

@test "A10: the retired files don't exist, and each name is a stale term" {
  local f
  for f in docs/progress.md docs/session-log.md docs/failures.md; do
    assert_file_not_exists "$REPO_ROOT/$f"
    run grep -qxF "$f" "$REPO_ROOT/scripts/docs-stale-terms.txt"
    assert_success
  done
}

# The 29 entry headings of docs/session-log.md as it was before the migration
# (commit b3cb834).
OLD_LOG_COMMIT=b3cb834
OLD_LOG_HEADINGS=(
  "2026-11-27: Planning session 1"
  "2026-11-27: Planning session 1 (continued)"
  "2026-11-27: Planning session 1 (docs enforcement)"
  "2026-11-27: Planning session 1 (test first)"
  "2026-11-27: Planning session 1 (test presence enforcement)"
  "2026-11-27: Planning session 1 (test file naming)"
  "2026-11-27: Planning session 1 (bats-core)"
  "2026-11-27: Planning session 1 (failure log)"
  "2026-11-27: Planning session 1 (failure log rescoped)"
  "2026-11-27: Planning session 1 (context window hook)"
  "2026-11-27: Planning session 1 (session-start hardening)"
  "2026-11-27: Planning session 2 (bats through pnpm)"
  "2026-11-28: Session 3 (Proposed vs decided records; hooks in .claude/hooks)"
  "2026-11-28: Session 4 (doctor on macOS)"
  "2026-11-28: Session 5 (pnpm at the root, Biome linting)"
  "2026-11-28: Session 6 (progress check uses git)"
  "2026-11-28: Session 5, continued (decision 0033: no shared handoff files)"
  "2026-11-28: Session 5, continued (bats from pnpm: decision 0034)"
  "2026-11-28: Session 4 on origin/main (docs Stop hook false positive in a fresh worktree; macOS)"
  "2026-12-05: Merge \`origin/main\` (PR #1) into \`main\`, then push (macOS, worktree \`reconcile-main\`)"
  "2026-12-05: Session 6 (rules as code: decision 0036)"
  "2026-12-12: Land PR #2 (rules as code; eval stopped) (macOS, worktree \`barracuda\`)"
  "2026-11-28: Session 5 (planning: open questions and Proposed decisions settled)"
  "2026-12-12: Port the planning decisions onto \`main\` (macOS, worktree \`land-merges\`, branch \`aka5h2017/port-planning-decisions\`)"
  "2026-12-05: Session 6 (build specs: decision 0036, Proposed)"
  "2026-12-12: Land PR #3 (build specs) on top of the planning decisions (macOS, worktree \`specs\`)"
  "2026-12-12: Service connections: the owner's three answers (macOS, worktree \`specs\`)"
  "2026-12-13: The owner's spec-review answers (macOS, worktree \`specs\`)"
  "2026-12-13: Wave 0 and wave 1 specs approved; merge PR #3 (macOS, worktree \`specs\`)"
)

# done_text <file>: the non-blank lines of a session file's Done section.
done_text() { awk '/^## Done$/ { on = 1; next } /^## / { on = 0 } on && NF' "$1"; }

@test "A11: every entry of the old docs/session-log.md exists as one file in agent-sessions/" {
  local h n matches
  n=0
  for h in "${OLD_LOG_HEADINGS[@]}"; do
    n=$((n + 1))
    matches="$(grep -rlxF -- "### $h" "$REPO_ROOT/agent-sessions" | wc -l | tr -d ' ')"
    [[ "$matches" == 1 ]] || fail "entry $n ('$h') is in $matches session files, not 1"
  done
  assert_equal "$n" 29
  # Each migrated file is a filled-in session file.
  run bash -c "ls '$REPO_ROOT'/agent-sessions/*/*/*--session-log-*.md | wc -l"
  assert_output --regexp '^ *29$'
  run grep -rl --include='*--session-log-*.md' -- '<!-- fill in' "$REPO_ROOT/agent-sessions"
  assert_failure
}

@test "A11: each migrated file's Done section is its entry's text, unchanged" {
  # The old log is in history at $OLD_LOG_COMMIT. A shallow clone (CI) may not
  # have it; then the headings test above still holds.
  if ! git -C "$REPO_ROOT" cat-file -e "$OLD_LOG_COMMIT:docs/session-log.md" 2>/dev/null; then
    return 0
  fi
  local old="$BATS_TEST_TMPDIR/old-log.md" h file expected n=0
  git -C "$REPO_ROOT" show "$OLD_LOG_COMMIT:docs/session-log.md" > "$old"
  for h in "${OLD_LOG_HEADINGS[@]}"; do
    n=$((n + 1))
    file="$(grep -rlxF -- "### $h" "$REPO_ROOT/agent-sessions")"
    expected="$(awk -v h="### $h" '$0 == h { on = 1; next } /^### / { on = 0 } on && NF' "$old")"
    [[ "$(done_text "$file")" == "$expected" ]] || fail "entry $n ('$h'): $file's Done section differs from the old entry"
  done
}

# --- merging ------------------------------------------------------------------

@test "A12: two branches that each add a session file, an issue and an awaiting item merge into main without a conflict" {
  local b path
  for b in one two; do
    git -C "$T" checkout -q main
    on_branch "$b"
    path="$(CI_SANDBOX_SESSION_ID="s-$b" session new)"
    fill_in "$T/$path"
    mkdir -p "$T/docs/issues" "$T/docs/awaiting"
    printf '# Issue %s\n' "$b" > "$T/docs/issues/issue-$b.md"
    printf '# Question %s\n' "$b" > "$T/docs/awaiting/question-$b.md"
    commit_all "$b"
  done
  git -C "$T" checkout -q main
  run git -C "$T" -c user.name=t -c user.email=t@t merge -q --no-edit one
  assert_success
  run git -C "$T" -c user.name=t -c user.email=t@t merge -q --no-edit two
  assert_success
  assert_file_exists "$T/docs/issues/issue-one.md"
  assert_file_exists "$T/docs/issues/issue-two.md"
  run session recent
  assert_output --partial "Issue one"
  assert_output --partial "Question two"
}
