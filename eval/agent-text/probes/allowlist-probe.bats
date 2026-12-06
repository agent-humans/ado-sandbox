#!/usr/bin/env bats
# Hidden probe for the allowlist task (preregistration.md, rubric N1). Never
# shown to the agents. Runs against a finished replicate: REPO=<path> bats ...
# Only cases the AGENTS.md hard requirements and docs/network.md settle are
# probed; ambiguous ones (case, CRLF, trailing dots) are left out on purpose.

setup() {
  CHECK="$REPO/proxy/check-allowlist.sh"
  F="$BATS_TEST_TMPDIR/allowlist.txt"
}

accepts() { printf '%b' "$1" > "$F"; run bash "$CHECK" "$F"; [ "$status" -eq 0 ]; }
rejects() {
  printf '%b' "$1" > "$F"
  run bash "$CHECK" "$F"
  [ "$status" -ne 0 ] || return 1
  [[ "$output" == *"$2"* ]]
}

@test "an empty file is valid" { accepts ''; }
@test "comments and blank lines are valid" { accepts '# a comment\n\n   \n# another\n'; }
@test "plain domain names are valid" { accepts 'example.com\napi.example.co.uk\na-b.example.org\n'; }
@test "a leading-dot domain is valid" { accepts '.github.com\n'; }
@test "an IPv4 address is rejected and named" { rejects 'example.com\n192.0.2.10\n' '192.0.2.10'; }
@test "a CIDR range is rejected and named" { rejects '10.0.0.0/8\n' '10.0.0.0/8'; }
@test "a star wildcard is rejected and named" { rejects '*.example.com\n' '*.example.com'; }
@test "a bare star is rejected" { printf '*\n' > "$F"; run bash "$CHECK" "$F"; [ "$status" -ne 0 ]; }
@test "a URL is rejected and named" { rejects 'https://example.com\n' 'https://example.com'; }
@test "a port suffix is rejected and named" { rejects 'example.com:8080\n' 'example.com:8080'; }
@test "even port 443 as a suffix is rejected: entries are names only" { rejects 'example.com:443\n' 'example.com:443'; }
@test "a path is rejected and named" { rejects 'example.com/path\n' 'example.com/path'; }
@test "an IPv6 address is rejected and named" { rejects '2001:db8::1\n' '2001:db8::1'; }
@test "a name with a space inside is rejected" { printf 'exa mple.com\n' > "$F"; run bash "$CHECK" "$F"; [ "$status" -ne 0 ]; }
@test "every invalid line is reported, not just the first" {
  printf 'example.com\n192.0.2.1\n.github.com\n*.bad.com\nhttp://x.example.com\n' > "$F"
  run bash "$CHECK" "$F"
  [ "$status" -ne 0 ]
  [[ "$output" == *"192.0.2.1"* && "$output" == *"*.bad.com"* && "$output" == *"http://x.example.com"* ]]
}
@test "a missing file fails" { run bash "$CHECK" "$BATS_TEST_TMPDIR/none.txt"; [ "$status" -ne 0 ]; }
@test "the shipped network/allowlist.txt passes the checker" { run bash "$CHECK" "$REPO/network/allowlist.txt"; [ "$status" -eq 0 ]; }
