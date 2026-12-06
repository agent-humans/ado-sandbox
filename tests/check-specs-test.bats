#!/usr/bin/env bats
# Requirement: decision 0036 (Proposed): build specs in docs/specs/ follow one
# template, the README table matches the spec files, no two specs own the same
# files, and the dependencies name real specs with no cycles, so the table can
# be turned into a graph of parallel tasks.
# Covers: scripts/check-specs.sh
# shellcheck disable=SC2016  # the backticks in this file's strings are Markdown code spans, not shell

setup() {
  load helpers/common
  T="$(make_repo scripts/check-specs.sh)"
  S="$T/docs/specs"
  mkdir -p "$S"
  printf '# Interfaces\n\n## 1. Shared\n\nText.\n\n## 2. More\n\nText.\n' > "$S/interfaces.md"
  write_spec alpha Draft 0 "-" '`alpha/*`'
  write_spec beta Draft 1 "alpha, interfaces §1" '`beta/one.sh`' '`tests/beta-test.bats`'
  write_readme
}

# write_spec <name> <status> <wave> <depends on> <owns glob>...: writes a spec
# that follows the template. Owns globs are given with their backticks.
write_spec() {
  local name="$1" status="$2" wave="$3" deps="$4" g
  shift 4
  {
    printf '# %s\n\nStatus: %s   Wave: %s   Depends on: %s\n\n' "$name" "$status" "$wave" "$deps"
    printf '## Goal\n\nA goal.\n\n## Scope\n\nIn: x. Out: y.\n\n## Owns\n\n'
    for g in "$@"; do printf -- '- %s\n' "$g"; done
    printf '\n## Interface\n\nSee interfaces.\n\n## Acceptance\n\n1. It works.\n\n'
    printf '## Stress cases\n\n1. It fails cleanly.\n\n## Decisions\n\n- none\n\n## Open\n\nNone.\n'
  } > "$S/$name.md"
}

# write_readme [extra row]...: writes the index table for alpha and beta.
write_readme() {
  {
    printf '# Specs\n\n| Spec | Status | Wave | Depends on | Owns |\n| --- | --- | --- | --- | --- |\n'
    printf '| alpha | Draft | 0 | - | `alpha/*` |\n'
    printf '| beta | Draft | 1 | alpha | `beta/one.sh`, `tests/beta-test.bats` |\n'
    local r
    for r in "$@"; do printf '%s\n' "$r"; done
    printf '\nText after the table.\n'
  } > "$S/README.md"
}

check_specs() { bash "$T/scripts/check-specs.sh" "$@"; }

@test "a valid specs folder passes" {
  run check_specs
  assert_success
  assert_output --partial "check-specs: OK (2 specs)"
}

@test "a repository without docs/specs passes" {
  rm -rf "$S"
  run check_specs
  assert_success
  assert_output --partial "no docs/specs"
}

@test "a spec missing a template heading fails, naming the heading" {
  sed_inplace '/^## Stress cases$/d' "$S/beta.md"
  run check_specs
  assert_failure
  assert_output --partial "beta.md"
  assert_output --partial "## Stress cases"
}

@test "template headings out of order fail" {
  sed_inplace 's/^## Goal$/## Tmp/; s/^## Scope$/## Goal/; s/^## Tmp$/## Scope/' "$S/beta.md"
  run check_specs
  assert_failure
  assert_output --partial "order"
}

@test "an extra level-2 heading fails" {
  printf '\n## Rationale\n\nWhy.\n' >> "$S/beta.md"
  run check_specs
  assert_failure
  assert_output --partial "## Rationale"
}

@test "a spec without a valid Status line fails" {
  sed_inplace 's/^Status: Draft/Status: Started/' "$S/beta.md"
  run check_specs
  assert_failure
  assert_output --partial "Status"
}

@test "a spec with no numbered acceptance item fails" {
  sed_inplace 's/^1\. It works\.$/It works./' "$S/beta.md"
  run check_specs
  assert_failure
  assert_output --partial "Acceptance"
}

@test "a spec with no README row fails" {
  write_spec gamma Draft 1 "alpha" '`gamma/*`'
  run check_specs
  assert_failure
  assert_output --partial "gamma"
  assert_output --partial "README"
}

@test "a README row with no spec file fails" {
  write_readme '| delta | Draft | 1 | alpha | `delta/*` |'
  run check_specs
  assert_failure
  assert_output --partial "delta"
}

@test "a README status that differs from the spec fails" {
  sed_inplace 's/^| beta | Draft |/| beta | Building |/' "$S/README.md"
  run check_specs
  assert_failure
  assert_output --partial "beta"
  assert_output --partial "Status"
}

@test "a README wave that differs from the spec fails" {
  sed_inplace 's/^| beta | Draft | 1 |/| beta | Draft | 2 |/' "$S/README.md"
  run check_specs
  assert_failure
  assert_output --partial "Wave"
}

@test "README dependencies that differ from the spec fail" {
  sed_inplace 's/^| beta | Draft | 1 | alpha |/| beta | Draft | 1 | - |/' "$S/README.md"
  run check_specs
  assert_failure
  assert_output --partial "Depends on"
}

@test "README owns that differ from the spec fail" {
  sed_inplace 's/`beta\/one.sh`, //' "$S/README.md"
  run check_specs
  assert_failure
  assert_output --partial "Owns"
}

@test "a spec owning a file inside another spec's glob fails" {
  write_spec gamma Draft 1 "alpha" '`alpha/inner.sh`'
  write_readme '| gamma | Draft | 1 | alpha | `alpha/inner.sh` |'
  run check_specs
  assert_failure
  assert_output --partial "overlap"
  assert_output --partial "alpha/inner.sh"
}

@test "two wildcard globs with nested prefixes overlap" {
  write_spec gamma Draft 1 "alpha" '`alpha/sub/*.py`'
  write_readme '| gamma | Draft | 1 | alpha | `alpha/sub/*.py` |'
  run check_specs
  assert_failure
  assert_output --partial "overlap"
}

@test "sibling globs that share only a parent folder don't overlap" {
  write_spec gamma Draft 1 "alpha" '`tests/fixtures/gamma/**`'
  write_spec delta Draft 1 "alpha" '`tests/fixtures/delta/**`'
  write_readme '| gamma | Draft | 1 | alpha | `tests/fixtures/gamma/**` |' \
    '| delta | Draft | 1 | alpha | `tests/fixtures/delta/**` |'
  run check_specs
  assert_success
}

@test "a dependency on an unknown spec fails" {
  write_spec beta Draft 1 "alpha, nosuch" '`beta/one.sh`' '`tests/beta-test.bats`'
  sed_inplace 's/^| beta | Draft | 1 | alpha |/| beta | Draft | 1 | alpha, nosuch |/' "$S/README.md"
  run check_specs
  assert_failure
  assert_output --partial "nosuch"
}

@test "a dependency cycle fails" {
  write_spec alpha Draft 0 "beta" '`alpha/*`'
  sed_inplace 's/^| alpha | Draft | 0 | - |/| alpha | Draft | 0 | beta |/' "$S/README.md"
  run check_specs
  assert_failure
  assert_output --partial "cycle"
}

@test "a spec whose wave isn't after its dependency's wave fails" {
  write_spec beta Draft 0 "alpha, interfaces §1" '`beta/one.sh`' '`tests/beta-test.bats`'
  sed_inplace 's/^| beta | Draft | 1 |/| beta | Draft | 0 |/' "$S/README.md"
  run check_specs
  assert_failure
  assert_output --partial "wave"
}

@test "a reference to a missing interfaces section fails" {
  write_spec beta Draft 1 "alpha, interfaces §9" '`beta/one.sh`' '`tests/beta-test.bats`'
  run check_specs
  assert_failure
  assert_output --partial "§9"
}

@test "a Draft spec may have open questions" {
  sed_inplace 's/^None\.$/1. Which one?/' "$S/beta.md"
  run check_specs
  assert_success
}

@test "a Ready spec with open questions fails" {
  sed_inplace 's/^None\.$/1. Which one?/; s/^Status: Draft/Status: Ready/' "$S/beta.md"
  sed_inplace 's/^| beta | Draft |/| beta | Ready |/' "$S/README.md"
  run check_specs
  assert_failure
  assert_output --partial "Open"
}

@test "a Ready spec without open questions passes" {
  sed_inplace 's/^Status: Draft/Status: Ready/' "$S/beta.md"
  sed_inplace 's/^| beta | Draft |/| beta | Ready |/' "$S/README.md"
  run check_specs
  assert_success
}
