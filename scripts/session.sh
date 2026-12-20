#!/usr/bin/env bash
# One file per agent session (decision 0033). Session files live in
# agent-sessions/YYYY/MM/<UTC time>--<branch>--<session id>.md, with YAML
# frontmatter and fixed sections; agent-sessions/README.md has the format.
#
# Usage:
#   scripts/session.sh new
#       Creates this session's file, filled in from git and the environment,
#       and prints its path. Refuses (exit 1) while the branch already has an
#       uncommitted file for this session id.
#   scripts/session.sh recent [--branch <name>]
#       Prints the latest handoffs from agent-sessions/ on every local branch
#       (or one), newest first, then the open docs/awaiting/ and docs/issues/
#       items by title. Plain text, one item per line.
#   scripts/session.sh check [--hook stop]
#       Exit 0 when the branch has no changes compared with main, or adds a
#       filled-in session file whose head matches: head is HEAD or one of its
#       ancestors, and nothing outside agent-sessions/ differs between head
#       and the working tree. Otherwise exit 1 with the reason on stderr.
#       With --hook stop (Claude Code's Stop hook), exit 2 instead, and never
#       block twice in a row.
#   scripts/session.sh head
#       Sets head in this session's file to HEAD. Commit the work first, then
#       run this, then commit the session file.
#   scripts/session.sh path
#       Prints this session's file, if it exists (used by the failure hook).
#
# The session id comes from CI_SANDBOX_SESSION_ID, then CLAUDE_CODE_SESSION_ID
# (or the hook input's session_id); without one, new makes one up.
# Exit codes: 0 OK, 1 check failed, 2 usage error.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

DIR="agent-sessions"
SECTIONS=("Goal" "Done" "Verified and not verified" "Failed attempts" "Learned" "Handoff" "Shell writes")
KEYS=(branch worktree base head agent machine status decisions)
PLACEHOLDER='<!-- fill in'
RECENT=5

usage() {
  echo "usage: session.sh new | recent [--branch <name>] | check [--hook stop] | head | path" >&2
  exit 2
}

die() {
  echo "session.sh: $*" >&2
  exit 1
}

in_git() { git rev-parse --is-inside-work-tree >/dev/null 2>&1; }

session_id() {
  local id="${CI_SANDBOX_SESSION_ID:-${CLAUDE_CODE_SESSION_ID:-${HOOK_SESSION_ID:-}}}"
  printf '%s' "$id"
}

# safe <text>: a file-name-safe form: anything but letters, digits, '.', '_'
# and '-' becomes '-' (so a branch's '/' does too).
safe() { printf '%s' "$1" | tr -c 'A-Za-z0-9._-' '-'; }

current_branch() { git symbolic-ref --quiet --short HEAD 2>/dev/null || true; }

# frontmatter_value <key>: reads a session file on stdin, prints the key's
# value from its frontmatter (CRLF tolerated).
frontmatter_value() {
  awk -v k="$1" '
    { sub(/\r$/, "") }
    NR == 1 && $0 == "---" { fm = 1; next }
    fm && $0 == "---" { exit }
    fm && index($0, k ":") == 1 { v = substr($0, length(k) + 2); sub(/^[ \t]+/, "", v); print v; exit }
  '
}

# section_text <heading>: reads a session file on stdin, prints the lines of
# that "## " section.
section_text() {
  awk -v h="## $1" '
    { sub(/\r$/, "") }
    $0 == h { on = 1; next }
    /^## / { on = 0 }
    on
  '
}

# Session files in the working tree, uncommitted ones included.
worktree_sessions() {
  [[ -d "$DIR" ]] || return 0
  find "$DIR" -type f -name '*.md' -not -name 'README.md' | sort
}

# my_files: this session's files in the working tree (by session id).
my_files() {
  local id f
  id="$(session_id)"
  [[ -n "$id" ]] || return 0
  while IFS= read -r f; do
    [[ "$(basename "$f" .md)" == *"--$(safe "$id")" ]] && printf '%s\n' "$f"
  done < <(worktree_sessions)
  return 0
}

cmd_new() {
  in_git || die "not in a git repository."
  local id branch now year month name path f base head worktree agent machine
  id="$(session_id)"
  if [[ -z "$id" ]]; then
    id="$(date -u '+%s')-$$-$RANDOM$RANDOM"
  fi
  branch="$(current_branch)"
  [[ -n "$branch" ]] || branch="detached"
  while IFS= read -r f; do
    if [[ -z "$(git ls-files -- "$f")" ]] || ! git diff --quiet HEAD -- "$f" 2>/dev/null; then
      die "this branch already has an uncommitted session file for session $id: $f. Edit it instead."
    fi
  done < <(CI_SANDBOX_SESSION_ID="$id" my_files)
  now="$(date -u '+%Y-%m-%dT%H%M%SZ')"
  year="${now:0:4}"
  month="${now:5:2}"
  name="$now--$(safe "$branch")--$(safe "$id").md"
  path="$DIR/$year/$month/$name"
  [[ -e "$path" ]] && die "$path already exists."
  head="$(git rev-parse HEAD 2>/dev/null || echo none)"
  base="$(git merge-base main HEAD 2>/dev/null || echo "$head")"
  worktree="$(basename "$ROOT")"
  if [[ -n "${CLAUDECODE:-}" ]]; then agent="claude-code"; else agent="${CI_SANDBOX_AGENT:-unknown}"; fi
  machine="$(uname -s 2>/dev/null || echo unknown) $(uname -m 2>/dev/null || echo unknown)"
  mkdir -p "$DIR/$year/$month"
  {
    echo "---"
    echo "branch: $branch"
    echo "worktree: $worktree"
    echo "base: $base"
    echo "head: $head"
    echo "agent: $agent"
    echo "machine: $machine"
    echo "status: handoff"
    echo "decisions: []"
    echo "session: $id"
    echo "---"
    echo
    echo "## Goal"
    echo
    echo "$PLACEHOLDER: what this session set out to do -->"
    echo
    echo "## Done"
    echo
    echo "$PLACEHOLDER: what was done, with the tests that went red, then green -->"
    echo
    echo "## Verified and not verified"
    echo
    echo "$PLACEHOLDER: which checks ran and passed; what couldn't run, and why -->"
    echo
    echo "## Failed attempts"
    echo
    echo "$PLACEHOLDER: failed implementation attempts, one line each, or None. The failure hook adds lines here -->"
    echo
    echo "## Learned"
    echo
    echo "$PLACEHOLDER: what the next session should know -->"
    echo
    echo "## Handoff"
    echo
    echo "$PLACEHOLDER: where the work stands and the next step, first line first -->"
    echo
    echo "## Shell writes"
    echo
    echo "$PLACEHOLDER: files changed through shell commands, and why, or None -->"
  } > "$path"
  printf '%s\n' "$path"
}

# The current session's file: the newest file for this session id, else the
# newest session file the branch adds compared with main (or, with no main,
# the newest in the working tree).
current_file() {
  local f
  f="$(my_files | tail -n 1)"
  if [[ -z "$f" ]]; then
    f="$(added_sessions | tail -n 1)"
  fi
  printf '%s' "$f"
}

# Session files the branch adds compared with main: committed, staged or
# untracked. Sorted by name, so the last is the newest.
added_sessions() {
  local base
  base="$(git merge-base main HEAD 2>/dev/null || true)"
  if [[ -z "$base" ]]; then
    worktree_sessions
    return 0
  fi
  {
    git diff --name-only --diff-filter=A "$base" -- "$DIR" 2>/dev/null || true
    git ls-files --others --exclude-standard -- "$DIR"
  } | grep -E '\.md$' | grep -v '/README\.md$' | grep -v '^agent-sessions/README\.md$' | sort -u | while IFS= read -r f; do
    [[ -f "$f" ]] && printf '%s\n' "$f"
  done
  return 0
}

cmd_head() {
  in_git || die "not in a git repository."
  local f head
  f="$(current_file)"
  [[ -n "$f" ]] || die "no session file for this session. Run: bash scripts/session.sh new"
  head="$(git rev-parse HEAD)"
  awk -v h="$head" '
    { line = $0; cr = sub(/\r$/, "", line) }
    NR == 1 && line == "---" { fm = 1; print; next }
    fm && line == "---" { fm = 0 }
    fm && index(line, "head:") == 1 { print "head: " h (cr ? "\r" : ""); next }
    { print }
  ' "$f" > "$f.tmp" && mv "$f.tmp" "$f"
  echo "head set to $head in $f"
}

cmd_path() {
  local f
  f="$(my_files | tail -n 1)"
  [[ -n "$f" ]] && printf '%s\n' "$f"
  return 0
}

# --- recent -------------------------------------------------------------------

cmd_recent() {
  local only="" ref f name time key branch status handoff
  while (( $# > 0 )); do
    case "$1" in
      --branch)
        [[ $# -ge 2 && -n "$2" ]] || usage
        only="$2"; shift 2 ;;
      *) usage ;;
    esac
  done
  # "<name>\t<branch ref, or @worktree>\t<path>", one per file,
  # each path once (the working tree first, then branches in ref order).
  local listing=""
  declare -A seen=()
  if in_git; then
    if [[ -z "$only" || "$only" == "$(current_branch)" ]]; then
      while IFS= read -r f; do
        seen[$f]=1
        listing+="$(basename "$f")"$'\t'"@worktree"$'\t'"$f"$'\n'
      done < <(worktree_sessions)
    fi
    while IFS= read -r ref; do
      [[ -n "$only" && "$ref" != "$only" ]] && continue
      while IFS= read -r f; do
        [[ "$f" == *.md && "$(basename "$f")" != README.md ]] || continue
        [[ -n "${seen[$f]+x}" ]] && continue
        seen[$f]=1
        listing+="$(basename "$f")"$'\t'"$ref"$'\t'"$f"$'\n'
      done < <(git ls-tree -r --name-only "refs/heads/$ref" -- "$DIR" 2>/dev/null || true)
    done < <(git for-each-ref --format='%(refname:short)' refs/heads 2>/dev/null)
  else
    while IFS= read -r f; do
      listing+="$(basename "$f")"$'\t'"@worktree"$'\t'"$f"$'\n'
    done < <(worktree_sessions)
  fi

  if [[ -z "${listing//[$'\n']/}" ]]; then
    echo "Handoffs: no sessions yet"
  else
    echo "Latest handoffs (newest first; agent-sessions/ on every local branch):"
    while IFS=$'\t' read -r name ref f; do
      [[ -z "$name" ]] && continue
      local text
      if [[ "$ref" == "@worktree" ]]; then text="$(cat "$f")"; else text="$(git show "refs/heads/$ref:$f" 2>/dev/null || true)"; fi
      branch="$(frontmatter_value branch <<< "$text")"
      status="$(frontmatter_value status <<< "$text")"
      time="${name%%--*}"
      handoff="$(section_text Handoff <<< "$text" | grep -v '^[[:space:]]*$' | grep -vF "$PLACEHOLDER" | head -n 1 || true)"
      echo "- $time · ${branch:-?} · ${status:-?} · $f · ${handoff:-(no handoff yet)}"
      while IFS= read -r key; do
        echo "  failed: ${key#- }"
      done < <(section_text "Failed attempts" <<< "$text" | grep -E '^- ' || true)
    done < <(printf '%s' "$listing" | sort -r -t $'\t' -k1,1 | head -n "$RECENT")
  fi

  list_items "docs/awaiting" "Awaiting the repository owner (docs/awaiting/; never resolve these yourself):"
  list_items "docs/issues" "Known issues (docs/issues/):"
  return 0
}

# list_items <folder> <heading>: each .md file in the folder by its title.
list_items() {
  local f title
  local -a files=()
  if [[ -d "$1" ]]; then
    while IFS= read -r f; do files+=("$f"); done < <(find "$1" -maxdepth 1 -name '*.md' -not -name 'README.md' | sort)
  fi
  echo "$2"
  if (( ${#files[@]} == 0 )); then
    echo "- none"
    return 0
  fi
  for f in "${files[@]}"; do
    title="$(sed 's/\r$//' "$f" | grep -m 1 -E '^# ' | sed 's/^# //' || true)"
    echo "- ${title:-$(basename "$f" .md)} ($f)"
  done
}

# --- check --------------------------------------------------------------------

check_problems() {
  in_git || { echo "not in a git repository, so session.sh can't tell what changed."; return; }
  if [[ -z "$(current_branch)" ]]; then
    echo "HEAD is detached. Check out a branch (decision 0031: every change in its own worktree and branch) and run the check again."
    return
  fi
  if ! git rev-parse --verify --quiet main >/dev/null; then
    echo "there is no main branch to compare with. session.sh check compares the branch with local main (decision 0031)."
    return
  fi
  local base f
  base="$(git merge-base main HEAD 2>/dev/null || true)"
  [[ -n "$base" ]] || { echo "this branch shares no history with main."; return; }

  local -a changed=()
  while IFS= read -r f; do [[ -n "$f" ]] && changed+=("$f"); done < <(
    { git diff --name-only "$base" 2>/dev/null || true
      git ls-files --others --exclude-standard; } | sort -u)
  (( ${#changed[@]} == 0 )) && return

  # Session files that were already on main are other sessions' history.
  while IFS= read -r f; do
    [[ -z "$f" ]] && continue
    echo "$f was committed by another session and has changed since. A session edits only its own file; put corrections in your own session file."
  done < <(git diff --name-only --diff-filter=MD "$base" -- "$DIR" 2>/dev/null | grep -v '^agent-sessions/README\.md$' || true)

  local file
  file="$(my_files | grep -Fx -f <(added_sessions) || true)"
  file="$(printf '%s' "$file" | tail -n 1)"
  [[ -n "$file" ]] || file="$(added_sessions | tail -n 1)"
  if [[ -z "$file" ]]; then
    local -a shown=("${changed[@]:0:10}")
    echo "this branch changes ${shown[*]}$( (( ${#changed[@]} > 10 )) && echo " (and $(( ${#changed[@]} - 10 )) more)") but adds no session file. Run: bash scripts/session.sh new, fill it in, commit the work, run bash scripts/session.sh head, and commit the session file (decision 0033)."
    return
  fi

  local text key value s body
  text="$(cat "$file")"
  for key in "${KEYS[@]}"; do
    value="$(frontmatter_value "$key" <<< "$text")"
    [[ -n "$value" ]] || echo "$file: the frontmatter has no '$key'. Fill it in."
  done
  for s in "${SECTIONS[@]}"; do
    if ! grep -qxF "## $s" <<< "${text//$'\r'/}"; then
      echo "$file has no '## $s' section."
      continue
    fi
    body="$(section_text "$s" <<< "$text" | grep -v '^[[:space:]]*$' || true)"
    if [[ -z "$body" || "$body" == *"$PLACEHOLDER"* ]]; then
      echo "$file: fill in the '## $s' section (replace the '$PLACEHOLDER' comment; write None if there is nothing)."
    fi
  done

  local head
  head="$(frontmatter_value head <<< "$text")"
  if [[ -z "$head" ]] || ! git rev-parse --verify --quiet "$head^{commit}" >/dev/null; then
    echo "$file: head '$head' is not a commit. Commit the work, then run: bash scripts/session.sh head, and commit the session file."
    return
  fi
  if ! git merge-base --is-ancestor "$head" HEAD 2>/dev/null; then
    echo "$file: head $head is not on this branch. Commit the work, then run: bash scripts/session.sh head, and commit the session file."
    return
  fi
  local -a after=()
  while IFS= read -r f; do [[ -n "$f" ]] && after+=("$f"); done < <(
    { git diff --name-only "$head" -- . ":(exclude)$DIR" 2>/dev/null || true
      git ls-files --others --exclude-standard -- . ":(exclude)$DIR"; } | sort -u)
  if (( ${#after[@]} > 0 )); then
    echo "$file: head is $head, but the branch has changes after it: ${after[*]:0:10}. Commit the work, then run: bash scripts/session.sh head, and commit the session file."
  fi
}

cmd_check() {
  local hook=""
  while (( $# > 0 )); do
    case "$1" in
      --hook)
        [[ "${2:-}" == "stop" ]] || usage
        hook="stop"; shift 2 ;;
      *) usage ;;
    esac
  done
  local input=""
  if [[ -n "$hook" ]]; then
    input="$(cat)"
    if printf '%s' "$input" | grep -q '"stop_hook_active"[[:space:]]*:[[:space:]]*true'; then
      exit 0
    fi
    HOOK_SESSION_ID="$(printf '%s' "$input" | grep -oE '"session_id"[[:space:]]*:[[:space:]]*"[^"]*"' | head -n 1 | sed -E 's/.*"([^"]*)"$/\1/' || true)"
    export HOOK_SESSION_ID
  fi
  local problems
  problems="$(check_problems)"
  if [[ -z "$problems" ]]; then
    [[ -z "$hook" ]] && echo "session check: OK"
    exit 0
  fi
  while IFS= read -r line; do echo "FAIL: $line" >&2; done <<< "$problems"
  if [[ -n "$hook" ]]; then
    echo "The session handoff isn't done (decision 0033). Fix the above before finishing." >&2
    exit 2
  fi
  exit 1
}

case "${1:-}" in
  new) shift; (( $# == 0 )) || usage; cmd_new ;;
  recent) shift; cmd_recent "$@" ;;
  check) shift; cmd_check "$@" ;;
  head) shift; (( $# == 0 )) || usage; cmd_head ;;
  path) shift; cmd_path ;;
  *) usage ;;
esac
