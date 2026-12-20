#!/usr/bin/env bash
# Checks the build specs in docs/specs/ (decision 0054, Proposed), so the
# README table can be turned straight into a graph of parallel tasks:
#   - every spec follows the template: a Status line, and exactly the
#     template's level-2 headings, in order, with numbered acceptance items;
#   - the README table has one row per spec, matching its status, wave,
#     dependencies and owned globs;
#   - no two specs own the same files (glob overlap);
#   - dependencies name real specs (or existing interfaces.md sections), with
#     no cycles, and each spec's wave comes after its dependencies' waves;
#   - a spec past Draft has no open questions.
# Specs are docs/specs/*.md except README.md and interfaces.md.
#
# Usage: scripts/check-specs.sh
# Exit code: 0 when every check passes (or there is no docs/specs/), 1
# otherwise. Failures go to stderr.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
DIR="docs/specs"

if [[ ! -d "$DIR" ]]; then
  echo "check-specs: no docs/specs folder; nothing to check"
  exit 0
fi

failures=0
fail() {
  echo "FAIL: $*" >&2
  failures=$((failures + 1))
}

HEADINGS=("Goal" "Scope" "Owns" "Interface" "Acceptance" "Stress cases" "Decisions" "Open")
HEADER_RE='^Status: (Draft|Ready|Building|Done)[[:space:]]+Wave: ([0-9]+)[[:space:]]+Depends on: (.+)$'

trim() {
  local s="$1"
  s="${s#"${s%%[![:space:]]*}"}"
  s="${s%"${s##*[![:space:]]}"}"
  printf '%s' "$s"
}

# section <file> <heading>: prints the lines under "## <heading>", up to the
# next level-2 heading.
section() {
  awk -v h="## $2" '
    { sub(/\r$/, "") }
    $0 == h { on = 1; next }
    /^## / { on = 0 }
    on
  ' "$1"
}

# split_list <text>: prints each comma-separated item, trimmed, without
# backticks; "-" (none) prints nothing.
split_list() {
  local item
  local -a items
  IFS=',' read -r -a items <<< "$1"
  for item in "${items[@]}"; do
    item="$(trim "${item//\`/}")"
    [[ -z "$item" || "$item" == "-" ]] && continue
    printf '%s\n' "$item"
  done
}

# sorted_csv: joins stdin lines, sorted, with commas.
sorted_csv() { sort | paste -sd, - ; }

has_wildcard() { [[ "$1" == *[\*\?\[]* ]]; }

# literal_prefix <glob>: the part before the first wildcard.
literal_prefix() { local g="$1"; printf '%s' "${g%%[\*\?\[]*}"; }

# overlaps <glob a> <glob b>: true when some path could match both. Each glob
# is tried as a path against the other; for two wildcard globs, a literal
# prefix that starts the other's prefix counts as an overlap (conservative).
overlaps() {
  local a="$1" b="$2" pa pb
  [[ "$a" == "$b" ]] && return 0
  # shellcheck disable=SC2053  # glob match on purpose
  [[ "$a" == $b || "$b" == $a ]] && return 0
  if has_wildcard "$a" && has_wildcard "$b"; then
    pa="$(literal_prefix "$a")"
    pb="$(literal_prefix "$b")"
    [[ "$pa" == "$pb"* || "$pb" == "$pa"* ]] && return 0
  fi
  return 1
}

declare -A status wave deps title
specs=()
owner_globs=() # "<spec>|<glob>"

# --- Spec files -------------------------------------------------------------
while IFS= read -r f; do
  name="$(basename "$f" .md)"
  [[ "$name" == "README" || "$name" == "interfaces" ]] && continue
  specs+=("$name")
  title[$name]="$(sed 's/\r$//' "$f" | grep -m 1 -E '^# ' | sed 's/^# //' || true)"
  if [[ ! "$name" =~ ^[a-z0-9][a-z0-9-]*$ ]]; then
    fail "$f: spec file names are lowercase-slug.md."
  fi

  header="$(grep -E '^Status: ' "$f" | head -n 1 | sed 's/\r$//' || true)"
  if [[ ! "$header" =~ $HEADER_RE ]]; then
    fail "$f: needs a line 'Status: <Draft|Ready|Building|Done>   Wave: <n>   Depends on: <specs, or ->'."
    status[$name]="?"; wave[$name]="?"; deps[$name]=""
  else
    status[$name]="${BASH_REMATCH[1]}"
    wave[$name]="${BASH_REMATCH[2]}"
    dep_specs=()
    while IFS= read -r d; do
      if [[ "$d" =~ ^interfaces[[:space:]]+§([0-9]+)$ ]]; then
        n="${BASH_REMATCH[1]}"
        if ! grep -qE "^## ${n}\. " "$DIR/interfaces.md" 2>/dev/null; then
          fail "$f depends on interfaces §$n, but $DIR/interfaces.md has no '## $n.' section."
        fi
      else
        dep_specs+=("$d")
      fi
    done < <(split_list "${BASH_REMATCH[3]}")
    deps[$name]="$(printf '%s\n' "${dep_specs[@]+"${dep_specs[@]}"}" | sed '/^$/d' | sorted_csv)"
  fi

  # Template headings: exactly these level-2 headings, in this order.
  mapfile -t found < <(grep -E '^## ' "$f" | sed 's/\r$//; s/^## //')
  for h in "${HEADINGS[@]}"; do
    printf '%s\n' "${found[@]}" | grep -qxF -- "$h" || fail "$f is missing the template heading '## $h'."
  done
  for h in "${found[@]}"; do
    known=0
    for k in "${HEADINGS[@]}"; do [[ "$h" == "$k" ]] && known=1; done
    (( known )) || fail "$f has '## $h', which isn't a template heading (use ### inside a section)."
  done
  if [[ "$(printf '%s\n' "${found[@]}")" != "$(printf '%s\n' "${HEADINGS[@]}")" ]] \
    && (( ${#found[@]} == ${#HEADINGS[@]} )); then
    fail "$f: template headings are out of order; the order is: ${HEADINGS[*]}."
  fi

  section "$f" "Acceptance" | grep -qE '^[0-9]+\. ' || fail "$f: ## Acceptance needs numbered items (1. ...)."
  section "$f" "Stress cases" | grep -qE '^[0-9]+\. ' || fail "$f: ## Stress cases needs numbered items (1. ...)."

  if [[ "${status[$name]}" != "Draft" && "${status[$name]}" != "?" ]] \
    && section "$f" "Open" | grep -qE '^([0-9]+\.|-) '; then
    fail "$f is ${status[$name]} but ## Open still has questions. A spec can't leave Draft while any remain."
  fi

  # Owns: one "- \`glob\`" bullet per line.
  globs=()
  # shellcheck disable=SC2016  # the backticks are Markdown code spans, not shell
  while IFS= read -r g; do globs+=("$g"); done < <(
    section "$f" "Owns" | grep -E '^- `' | sed -E 's/^- `([^`]+)`.*/\1/')
  (( ${#globs[@]} )) || fail "$f: ## Owns needs at least one '- \`glob\`' line."
  for g in "${globs[@]+"${globs[@]}"}"; do owner_globs+=("$name|$g"); done
  owns_of_spec="$(printf '%s\n' "${globs[@]+"${globs[@]}"}" | sed '/^$/d' | sorted_csv)"
  declare "owns_${name//-/_}=$owns_of_spec"
done < <(find "$DIR" -maxdepth 1 -name '*.md' | sort)

# --- README table -------------------------------------------------------------
README="$DIR/README.md"
declare -A row_seen
if [[ ! -f "$README" ]]; then
  fail "$README is missing: it holds the spec table."
else
  # Two table forms: the hand-written one (Spec, Status, Wave, Depends on,
  # Owns), and the one scripts/gen-registries.sh writes, with a Title column
  # after Spec and "|" in cells escaped as "\|" (decision 0055).
  in_table=0
  with_title=0
  SEP=$'\x01'
  while IFS= read -r line; do
    line="${line%$'\r'}"
    if [[ "$line" =~ ^\|[[:space:]]*Spec[[:space:]]*\|[[:space:]]*Status[[:space:]]*\|[[:space:]]*Wave[[:space:]]*\|[[:space:]]*Depends\ on[[:space:]]*\|[[:space:]]*Owns[[:space:]]*\|$ ]]; then
      in_table=1; with_title=0; continue
    fi
    if [[ "$line" =~ ^\|[[:space:]]*Spec[[:space:]]*\|[[:space:]]*Title[[:space:]]*\|[[:space:]]*Status[[:space:]]*\|[[:space:]]*Wave[[:space:]]*\|[[:space:]]*Depends\ on[[:space:]]*\|[[:space:]]*Owns[[:space:]]*\|$ ]]; then
      in_table=1; with_title=1; continue
    fi
    (( in_table )) || continue
    [[ "$line" == \|* ]] || { in_table=0; continue; }
    [[ "$line" =~ ^\|[[:space:]-]+\| ]] && [[ ! "$line" =~ [a-z0-9] ]] && continue
    line="${line//\\|/$SEP}"
    if (( with_title )); then
      IFS='|' read -r _ c_spec c_title c_status c_wave c_deps c_owns _ <<< "$line"
    else
      IFS='|' read -r _ c_spec c_status c_wave c_deps c_owns _ <<< "$line"
    fi
    r_spec="$(trim "${c_spec//\`/}")"
    row_seen[$r_spec]=1
    if [[ -z "${status[$r_spec]+x}" ]]; then
      fail "$README has a row for '$r_spec', but there is no $DIR/$r_spec.md."
      continue
    fi
    if (( with_title )); then
      r_title="$(trim "${c_title//$SEP/|}")"
      [[ "$r_title" == "${title[$r_spec]}" ]] \
        || fail "$README: '$r_spec' Title is '$r_title', but the spec's title is '${title[$r_spec]}'."
    fi
    [[ "$(trim "$c_status")" == "${status[$r_spec]}" ]] \
      || fail "$README: '$r_spec' Status is '$(trim "$c_status")', but the spec says '${status[$r_spec]}'."
    [[ "$(trim "$c_wave")" == "${wave[$r_spec]}" ]] \
      || fail "$README: '$r_spec' Wave is '$(trim "$c_wave")', but the spec says '${wave[$r_spec]}'."
    r_deps="$(split_list "$c_deps" | { grep -vE '^interfaces[[:space:]]+§[0-9]+$' || true; } | sorted_csv)"
    [[ "$r_deps" == "${deps[$r_spec]}" ]] \
      || fail "$README: '$r_spec' Depends on is '${r_deps:--}', but the spec says '${deps[$r_spec]:--}'."
    r_owns="$(split_list "$c_owns" | sorted_csv)"
    var="owns_${r_spec//-/_}"
    [[ "$r_owns" == "${!var:-}" ]] \
      || fail "$README: '$r_spec' Owns is '$r_owns', but the spec's ## Owns lists '${!var:-}'."
  done < "$README"
  for s in "${specs[@]+"${specs[@]}"}"; do
    [[ -n "${row_seen[$s]+x}" ]] || fail "$DIR/$s.md has no row in the $README table."
  done
fi

# --- Ownership overlap --------------------------------------------------------
n=${#owner_globs[@]}
for ((i = 0; i < n; i++)); do
  for ((j = i + 1; j < n; j++)); do
    sa="${owner_globs[i]%%|*}"; ga="${owner_globs[i]#*|}"
    sb="${owner_globs[j]%%|*}"; gb="${owner_globs[j]#*|}"
    [[ "$sa" == "$sb" ]] && continue
    if overlaps "$ga" "$gb"; then
      fail "Owns overlap: $sa owns '$ga' and $sb owns '$gb'. Each file belongs to one spec."
    fi
  done
done

# --- Dependencies: known, acyclic, waves in order ------------------------------
declare -A visit # 0 unvisited, 1 in progress, 2 done
for s in "${specs[@]+"${specs[@]}"}"; do
  while IFS= read -r d; do
    [[ -z "$d" ]] && continue
    if [[ -z "${status[$d]+x}" ]]; then
      fail "$DIR/$s.md depends on '$d', which isn't a spec in $DIR."
    elif [[ "${wave[$s]}" =~ ^[0-9]+$ && "${wave[$d]}" =~ ^[0-9]+$ ]] && (( wave[$s] <= wave[$d] )); then
      fail "$DIR/$s.md is in wave ${wave[$s]}, but it depends on '$d' in wave ${wave[$d]}: its wave must be later."
    fi
  done < <(tr ',' '\n' <<< "${deps[$s]}")
done

cycle_found=0
dfs() {
  local s="$1" d
  visit[$s]=1
  while IFS= read -r d; do
    [[ -z "$d" || -z "${status[$d]+x}" ]] && continue
    if [[ "${visit[$d]:-0}" == 1 ]]; then
      (( cycle_found )) || fail "Dependency cycle through '$s' and '$d'. Specs must form a graph with no cycles."
      cycle_found=1
    elif [[ "${visit[$d]:-0}" == 0 ]]; then
      dfs "$d"
    fi
  done < <(tr ',' '\n' <<< "${deps[$s]}")
  visit[$s]=2
}
for s in "${specs[@]+"${specs[@]}"}"; do
  [[ "${visit[$s]:-0}" == 0 ]] && dfs "$s"
done

if (( failures > 0 )); then
  echo "check-specs: $failures problem(s) found in $DIR. See $README for the spec format." >&2
  exit 1
fi
echo "check-specs: OK (${#specs[@]} specs)"
