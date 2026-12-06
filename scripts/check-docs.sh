#!/usr/bin/env bash
# Checks that the docs follow the rules in AGENTS.md and the update-docs skill.
# Usage: scripts/check-docs.sh [--no-progress]
#   --no-progress  skip the "docs/progress.md is up to date" check (used after
#                  each edit, while a change is still in progress)
# Exit code: 0 when every check passes, 1 otherwise. Failures go to stderr.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

check_progress=1
if [[ "${1:-}" == "--no-progress" ]]; then
  check_progress=0
fi

failures=0
fail() {
  echo "FAIL: $*" >&2
  failures=$((failures + 1))
}

# AGENTS.md is a short index (decision 0028).
LIMIT=100
STALE_TERMS="scripts/docs-stale-terms.txt"

# Docs that describe the present. The append-only history files (decision
# records, docs/session-log.md, docs/failures.md) are excluded: they may name
# old things, and appending to them doesn't require a progress update.
HISTORY_DOCS=(docs/session-log.md docs/failures.md)
current_docs=(AGENTS.md CLAUDE.md)
while IFS= read -r f; do current_docs+=("$f"); done < <(find docs -maxdepth 1 -name '*.md' -not -name 'failures.md' -not -name 'session-log.md' | sort)
while IFS= read -r f; do current_docs+=("$f"); done < <(find .claude/skills -name 'SKILL.md' 2>/dev/null | sort)

decision_records=()
while IFS= read -r f; do decision_records+=("$f"); done < <(find docs/decisions -maxdepth 1 -name '[0-9][0-9][0-9][0-9]-*.md' 2>/dev/null | sort)

# Prints a doc's text for checking. For progress.md, drops the append-only
# session log, which is history.
doc_text() {
  if [[ "$1" == "docs/progress.md" ]]; then
    sed '/^## Session log/,$d' "$1"
  else
    cat "$1"
  fi
}

# 1. AGENTS.md line limit.
lines=$(wc -l < AGENTS.md | tr -d ' ')
if (( lines > LIMIT )); then
  fail "AGENTS.md has $lines lines; the hard limit is $LIMIT. Move detail to docs/ (see the update-docs skill)."
fi

# 2. Stale terms: names that were renamed or removed must not come back.
if [[ -f "$STALE_TERMS" ]]; then
  while IFS= read -r term || [[ -n "$term" ]]; do
    term="${term%$'\r'}"
    [[ -z "$term" || "$term" == \#* ]] && continue
    for f in "${current_docs[@]}"; do
      [[ -f "$f" ]] || continue
      if doc_text "$f" | grep -qF -- "$term"; then
        fail "$f mentions '$term', which is listed in $STALE_TERMS as removed or renamed."
      fi
    done
  done < "$STALE_TERMS"
fi

# 3. Every doc in docs/ is listed in AGENTS.md.
for f in docs/*.md; do
  grep -qF "$f" AGENTS.md || fail "$f is not listed in the AGENTS.md documentation table."
done
if [[ -d docs/decisions ]]; then
  grep -qF "docs/decisions/" AGENTS.md || fail "docs/decisions/ is not listed in AGENTS.md."
fi
# Every skill is linked from AGENTS.md, so agents without skill support find
# the rules it holds (decision 0028).
while IFS= read -r f; do
  f="${f#./}"
  grep -qF "$f" AGENTS.md || fail "$f is not linked from AGENTS.md. Add it to the skills index."
done < <(find .claude/skills -name 'SKILL.md' 2>/dev/null | sort)

# 4. Relative links to .md files and folders resolve. Code blocks and inline
#    code are ignored, so examples don't count. Links to planned files that
#    aren't .md (for example network/allowlist.txt) are not checked.
check_links() {
  local file="$1" dir target path
  dir="$(dirname "$file")"
  # shellcheck disable=SC2016  # the backticks in the awk and sed below are Markdown code spans, not shell
  while IFS= read -r target; do
    target="${target#](}"
    case "$target" in
      http://*|https://*|mailto:*) continue ;;
    esac
    case "$target" in
      *.md|*/) ;;
      *) continue ;;
    esac
    path="$dir/$target"
    [[ -e "$path" ]] || fail "$file links to '$target', which does not exist."
  done < <(awk '/^```/{f=!f; next} !f' "$file" | sed 's/`[^`]*`//g' | grep -oE '\]\([^)#[:space:]]+' || true)
}
# Decision records are history, like the session log: they may link to docs
# that were removed later, and they can't be edited (decision 0036). The build
# specs (decision 0054) are checked for links too.
spec_docs=()
while IFS= read -r f; do spec_docs+=("$f"); done < <(find docs/specs -maxdepth 1 -name '*.md' 2>/dev/null | sort)
for f in "${current_docs[@]}" docs/decisions/README.md "${spec_docs[@]+"${spec_docs[@]}"}"; do
  [[ -f "$f" ]] || continue
  check_links "$f"
done

# last_status: reads a decision record on stdin and prints the status on the
# last "- YYYY-MM-DD: <status>" line of its "## Status history" section, or
# nothing when there is none.
last_status() {
  awk '
    { sub(/\r$/, "") }
    /^## Status history/ { in_history = 1; next }
    /^## / { in_history = 0 }
    in_history && /^- [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]: / { status = substr($0, 15) }
    END { print status }
  '
}

# An explicit status (decision 0026): Proposed, Accepted, Rejected,
# Deprecated or "Superseded by NNNN", optionally followed by a note.
STATUS_RE='^((Proposed|Accepted|Rejected|Deprecated)([^A-Za-z].*)?|Superseded by .+)$'

# 5. Decision records: naming, numbering, index, explicit status.
if [[ -d docs/decisions ]]; then
  expected=1
  for f in "${decision_records[@]}"; do
    name="$(basename "$f")"
    [[ "$name" == "0000-template.md" ]] && continue
    if [[ ! "$name" =~ ^[0-9]{4}-[a-z0-9-]+\.md$ ]]; then
      fail "$f: name must be NNNN-lowercase-slug.md."
      continue
    fi
    num=$((10#${name:0:4}))
    if (( num != expected )); then
      fail "$f: expected record number $(printf '%04d' "$expected"). Numbers are sequential with no gaps or duplicates."
    fi
    expected=$((num + 1))
    grep -qF "($name)" docs/decisions/README.md || fail "$f is not in the index in docs/decisions/README.md."
    if ! grep -q '^## Status history' "$f"; then
      fail "$f has no explicit status: no '## Status history' section."
    elif [[ ! "$(last_status < "$f")" =~ $STATUS_RE ]]; then
      fail "$f has no explicit status: the last status history line must be Proposed, Accepted, Rejected, Deprecated or Superseded by NNNN."
    fi
  done
fi

# 6. Decided records are append-only (decision 0026; needs git and at least
#    one commit). A record whose committed status is Proposed is a draft and
#    may be edited. No record may be deleted.
if git rev-parse --verify HEAD >/dev/null 2>&1; then
  while IFS=$'\t' read -r _ deleted path; do
    [[ -z "${path:-}" ]] && continue
    if [[ "$deleted" != "0" ]]; then
      if [[ "$(git show "HEAD:$path" 2>/dev/null | last_status)" =~ ^Proposed([^A-Za-z].*)?$ ]]; then
        continue
      fi
      fail "$path: $deleted line(s) removed or changed. Decided records are append-only (only Proposed records are drafts); write a new record instead."
    fi
  done < <(git diff HEAD --numstat -- 'docs/decisions/[0-9]*.md' 2>/dev/null)
  while IFS= read -r path; do
    [[ -n "$path" ]] && fail "$path was deleted. Decision records are append-only."
  done < <(git diff HEAD --name-only --diff-filter=D -- docs/decisions 2>/dev/null)
else
  echo "note: append-only check for decision records skipped (no git repository or no commits yet)."
fi

# 7. docs/progress.md is updated after ANY change in the repository (docs,
#    code, tests, settings), so the next session never inherits a stale state.
#    Exempt: git internals, vendored code, installed packages (node_modules,
#    decision 0029), local files, and the append-only history files. In a git
#    repository, git decides what changed (decision
#    0032): uncommitted and untracked files, and files committed since
#    progress.md was last committed. Elsewhere, modification times decide.
exempt_from_progress() {
  local h
  case "$1" in
    docs/progress.md|*.local.*|.git|.git/*|vendor/*|node_modules/*) return 0 ;;
  esac
  for h in "${HISTORY_DOCS[@]}"; do [[ "$1" == "$h" ]] && return 0; done
  return 1
}
show_list() {
  local -a items=("$@")
  local shown="${items[*]:0:10}"
  (( ${#items[@]} > 10 )) && shown="$shown (and $(( ${#items[@]} - 10 )) more)"
  printf '%s' "$shown"
}
PROGRESS_HINT="Update its current state, known issues, next steps and awaiting-owner list, and append an entry to docs/session-log.md."
if (( check_progress == 1 )) && [[ -f docs/progress.md ]]; then
  newer=()
  if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    # Uncommitted changes (staged, unstaged, deleted) and untracked files that
    # git doesn't ignore.
    dirty=()
    while IFS= read -r f; do dirty+=("$f"); done < <(
      { git diff HEAD --name-only 2>/dev/null || true
        git ls-files --others --exclude-standard; } | sort -u)
    progress_dirty=0
    for f in "${dirty[@]}"; do [[ "$f" == docs/progress.md ]] && progress_dirty=1; done
    # A change in the working tree needs progress.md changed too, and no older.
    for f in "${dirty[@]}"; do
      exempt_from_progress "$f" && continue
      if (( progress_dirty == 0 )) || [[ "$f" -nt docs/progress.md ]]; then
        newer+=("$f")
      fi
    done
    # Files committed since progress.md was last committed, unless progress.md
    # is being updated now.
    if (( progress_dirty == 0 )) && git rev-parse --verify HEAD >/dev/null 2>&1; then
      since="$(git log -1 --format=%H -- docs/progress.md)"
      [[ -z "$since" ]] && since="$(git hash-object -t tree /dev/null)"
      committed=()
      while IFS= read -r f; do
        exempt_from_progress "$f" || committed+=("$f")
      done < <(git diff --name-only "$since" HEAD)
      if (( ${#committed[@]} > 0 )); then
        fail "docs/progress.md was not updated after commits that changed: $(show_list "${committed[@]}"). $PROGRESS_HINT"
      fi
    fi
  else
    while IFS= read -r f; do
      f="${f#./}"
      exempt_from_progress "$f" && continue
      [[ "$f" -nt docs/progress.md ]] && newer+=("$f")
    done < <(find . -type f -not -path './.git/*' -not -path './vendor/*' -not -path './node_modules/*' | sort)
  fi
  if (( ${#newer[@]} > 0 )); then
    fail "docs/progress.md is older than: $(show_list "${newer[@]}"). $PROGRESS_HINT"
  fi
fi

# 8. The build specs in docs/specs/ follow their template, match the README
#    table, own no file twice and depend on each other without cycles
#    (scripts/check-specs.sh, decision 0036).
if [[ -d docs/specs ]]; then
  if [[ ! -f scripts/check-specs.sh ]]; then
    fail "docs/specs/ exists, but scripts/check-specs.sh, which checks it, is missing."
  elif ! specs_out="$(bash scripts/check-specs.sh 2>&1)"; then
    fail "docs/specs: $specs_out"
  else
    echo "$specs_out"
  fi
fi

if (( failures > 0 )); then
  echo "check-docs: $failures problem(s) found. Follow .claude/skills/update-docs/SKILL.md to fix them." >&2
  exit 1
fi
echo "check-docs: OK (AGENTS.md $lines/$LIMIT lines)"
