#!/usr/bin/env bash
# Checks that the docs follow the rules in AGENTS.md and the update-docs skill.
# Usage: scripts/check-docs.sh
# Exit code: 0 when every check passes, 1 otherwise, 2 on a usage error.
# Failures go to stderr.
#
# Session handoff is checked by scripts/session.sh check, a Stop hook of its
# own (decision 0033), not here.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

if (( $# > 0 )); then
  echo "usage: scripts/check-docs.sh (no options)" >&2
  exit 2
fi

shopt -s nullglob

failures=0
fail() {
  echo "FAIL: $*" >&2
  failures=$((failures + 1))
}

# AGENTS.md is a short index (decision 0028).
LIMIT=100
STALE_TERMS="scripts/docs-stale-terms.txt"

# Docs that describe the present: AGENTS.md, CLAUDE.md, docs/*.md, the
# issues and owner questions (decision 0033), and the skills. History is
# excluded: decision records and agent-sessions/ may name old things.
current_docs=(AGENTS.md CLAUDE.md)
while IFS= read -r f; do current_docs+=("$f"); done < <(find docs -maxdepth 1 -name '*.md' 2>/dev/null | sort)
while IFS= read -r f; do current_docs+=("$f"); done < <(find docs/issues docs/awaiting -maxdepth 1 -name '*.md' 2>/dev/null | sort)
while IFS= read -r f; do current_docs+=("$f"); done < <(find .claude/skills -name 'SKILL.md' 2>/dev/null | sort)

# Decision records: numbered (NNNN-slug.md, before decision 0055) and dated
# (YYYY-MM-DD-slug.md, decision 0055).
DATED_RE='^[0-9]{4}-[0-9]{2}-[0-9]{2}-[a-z0-9]+(-[a-z0-9]+)*\.md$'
DATED_PREFIX_RE='^[0-9]{4}-[0-9]{2}-[0-9]{2}-'
NUMBERED_RE='^[0-9]{4}-[a-z0-9-]+\.md$'
numbered_records=()
dated_records=()
while IFS= read -r f; do
  name="$(basename "$f")"
  if [[ "$name" =~ $DATED_PREFIX_RE ]]; then
    dated_records+=("$f")
  else
    numbered_records+=("$f")
  fi
done < <(find docs/decisions -maxdepth 1 -name '[0-9][0-9][0-9][0-9]-*.md' 2>/dev/null | sort)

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
      if grep -qF -- "$term" "$f"; then
        fail "$f mentions '$term', which is listed in $STALE_TERMS as removed or renamed."
      fi
    done
  done < "$STALE_TERMS"
fi

# 3. Every doc in docs/ is listed in AGENTS.md, and so are the folders of
#    one-file-each items (decision 0033).
for f in docs/*.md; do
  grep -qF "$f" AGENTS.md || fail "$f is not listed in the AGENTS.md documentation table."
done
if [[ -d docs/decisions ]]; then
  grep -qF "docs/decisions/" AGENTS.md || fail "docs/decisions/ is not listed in AGENTS.md."
fi
for d in docs/issues docs/awaiting agent-sessions; do
  [[ -d "$d" ]] || continue
  grep -qF "$d/" AGENTS.md || fail "$d/ is not listed in AGENTS.md."
done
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
# Decision records and session files are history: they may link to docs that
# were removed later, and they can't be edited (decisions 0036, 0033). The
# build specs (decision 0054) are checked for links too.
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

# record_date: reads a record on stdin, prints its "- **Date:** YYYY-MM-DD".
record_date() {
  sed 's/\r$//' | grep -m 1 -E '^- \*\*Date:\*\* ' | sed -E 's/^- \*\*Date:\*\* *//; s/[[:space:]].*$//' || true
}

# An explicit status (decision 0026): Proposed, Accepted, Rejected,
# Deprecated or "Superseded by <record>", optionally followed by a note.
STATUS_RE='^((Proposed|Accepted|Rejected|Deprecated)([^A-Za-z].*)?|Superseded by .+)$'

check_status() {
  local f="$1"
  if ! grep -q '^## Status history' "$f"; then
    fail "$f has no explicit status: no '## Status history' section."
  elif [[ ! "$(last_status < "$f")" =~ $STATUS_RE ]]; then
    fail "$f has no explicit status: the last status history line must be Proposed, Accepted, Rejected, Deprecated or Superseded by <record>."
  fi
}

# 5. Decision records: naming, numbering, index, explicit status.
#    Numbered records are sequential with no gaps. Once dated names start
#    (decision 0055), docs/decisions/README.md says "Numbered records end at
#    NNNN.", and no numbered record may come after that number.
if [[ -d docs/decisions ]]; then
  last_numbered="$(sed 's/\r$//' docs/decisions/README.md 2>/dev/null | grep -m 1 -oE 'Numbered records end at [0-9]{4}' | grep -oE '[0-9]{4}$' || true)"
  expected=1
  for f in "${numbered_records[@]+"${numbered_records[@]}"}"; do
    name="$(basename "$f")"
    [[ "$name" == "0000-template.md" ]] && continue
    if [[ ! "$name" =~ $NUMBERED_RE ]]; then
      fail "$f: name must be NNNN-lowercase-slug.md (or, for a new record, YYYY-MM-DD-<slug>.md)."
      continue
    fi
    num=$((10#${name:0:4}))
    if [[ -n "$last_numbered" ]] && (( num > 10#$last_numbered )); then
      fail "$f: numbered records end at $last_numbered (decision 0055). Name a new record YYYY-MM-DD-<slug>.md, after its Date: line."
      continue
    fi
    if (( num != expected )); then
      fail "$f: expected record number $(printf '%04d' "$expected"). Numbers are sequential with no gaps or duplicates."
    fi
    expected=$((num + 1))
    grep -qF "($name)" docs/decisions/README.md || fail "$f is not in the index in docs/decisions/README.md."
    check_status "$f"
  done
  declare -A dated_slugs=()
  for f in "${dated_records[@]+"${dated_records[@]}"}"; do
    name="$(basename "$f")"
    if [[ ! "$name" =~ $DATED_RE ]]; then
      fail "$f: a dated record is named YYYY-MM-DD-<slug>.md, with a lowercase slug of letters, digits and hyphens (decision 0055)."
      continue
    fi
    file_date="${name:0:10}"
    slug="${name:11}"
    slug="${slug%.md}"
    if [[ -n "${dated_slugs[$slug]+x}" ]]; then
      fail "$f: duplicate slug '$slug', also used by ${dated_slugs[$slug]}. Give each record a distinct slug (decision 0055)."
    else
      dated_slugs[$slug]="$f"
    fi
    date_line="$(record_date < "$f")"
    if [[ "$date_line" != "$file_date" ]]; then
      fail "$f: the file name's date is $file_date, but its Date: line says '${date_line:-nothing}'. They must match (decision 0055)."
    fi
    grep -qF "($name)" docs/decisions/README.md || fail "$f is not in the index in docs/decisions/README.md."
    check_status "$f"
  done
fi

# 6. Decided records are append-only (decision 0026; needs git and at least
#    one commit). A record whose committed status is Proposed is a draft and
#    may be edited. No record may be deleted.
if git rev-parse --verify HEAD >/dev/null 2>&1; then
  while IFS=$'\t' read -r _ deleted path; do
    [[ -z "${path:-}" ]] && continue
    # The template isn't a record.
    [[ "$path" == "docs/decisions/0000-template.md" ]] && continue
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

# 7. The generated tables are current (decision 0055): the decision index,
#    the architecture §9 summary and the spec table are written only by
#    scripts/gen-registries.sh.
if [[ ! -f scripts/gen-registries.sh ]]; then
  fail "scripts/gen-registries.sh is missing, so the generated tables can't be checked (decision 0055)."
elif ! gen_out="$(bash scripts/gen-registries.sh --check 2>&1)"; then
  fail "$gen_out"
fi

# 8. The build specs in docs/specs/ follow their template, match the README
#    table, own no file twice and depend on each other without cycles
#    (scripts/check-specs.sh, decision 0054).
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
