#!/usr/bin/env bats
# Requirement: the service-connections spec (docs/specs/service-connections.md),
# interfaces §13, decision 0056 and 2026-12-20-env-sh-keeps-login-variables.
# The inner bash -c scripts are single-quoted on purpose: they expand in the
# inner shell, and the backticks in A14 are Markdown code spans.
# shellcheck disable=SC2016
# Each test is named after the spec item it checks: A<n> for Acceptance n,
# S<n> for Stress case n.
#
# connections.py runs on the host, in a throwaway copy of the repository
# that has a test allowlist (the real network/allowlist.txt is never read or
# changed). env.sh is sourced on the host. login.sh runs in a throwaway
# ubuntu:26.04 container with --network none and a fake az, because it needs
# the vsts user and /dev/shm; those tests are tagged docker.
#
# Covers: bin/connections.py sandbox/connections/*

bats_require_minimum_version 1.5.0

setup() {
  load helpers/common
  load helpers/connections
  # the user's own connections folder, for the real sign-in test (S7) only
  REAL_CONNECTIONS_DIR="${CI_SANDBOX_CONNECTIONS_DIR:-$HOME/.ci-sandbox/connections}"
  export CI_SANDBOX_CONNECTIONS_DIR="$BATS_TEST_TMPDIR/connections"
  mkdir -p "$CI_SANDBOX_CONNECTIONS_DIR"
  TENANT=11111111-1111-1111-1111-111111111111
  CLIENT=22222222-2222-2222-2222-222222222222
  SUB=33333333-3333-3333-3333-333333333333
  SECRET="fake-secret-value-for-tests-1"
  PEM_FILE="$(fixture service-connections/certificate.pem)"
  PEM="$(cat "$PEM_FILE")"$'\n'
  ENV_SH="$REPO_ROOT/sandbox/connections/env.sh"
  LOGIN_SH="$REPO_ROOT/sandbox/connections/login.sh"
}

# conn_repo [allowlist fixture]: a throwaway repository holding
# bin/connections.py and a test network/allowlist.txt. Sets REPO.
conn_repo() {
  REPO="$(make_repo bin/connections.py)"
  mkdir -p "$REPO/network"
  cp "$(fixture "service-connections/${1:-allowlist-azure.txt}")" "$REPO/network/allowlist.txt"
}

conns() { python3 "$REPO/bin/connections.py" "$@"; }

# write_secret <name> [secret]: a valid connection file with a client secret.
write_secret() {
  local f="$CI_SANDBOX_CONNECTIONS_DIR/$1.env"
  printf 'TENANT_ID=%s\nCLIENT_ID=%s\nCLIENT_SECRET=%s\nSUBSCRIPTION_ID=%s\n' \
    "$TENANT" "$CLIENT" "${2:-$SECRET}" "$SUB" > "$f"
  chmod 600 "$f"
}

# write_cert <name>: a valid connection file with a certificate path.
write_cert() {
  local f="$CI_SANDBOX_CONNECTIONS_DIR/$1.env"
  printf 'TENANT_ID=%s\nCLIENT_ID=%s\nCERTIFICATE_PATH=%s\nSUBSCRIPTION_ID=%s\n' \
    "$TENANT" "$CLIENT" "$PEM_FILE" "$SUB" > "$f"
  chmod 600 "$f"
}

# write_raw <name> <content>: a connection file with exactly this content.
write_raw() {
  printf '%s' "$2" > "$CI_SANDBOX_CONNECTIONS_DIR/$1.env"
  chmod 600 "$CI_SANDBOX_CONNECTIONS_DIR/$1.env"
}

# export_to <file> <name>: runs export, stdout to <file>; returns its exit code.
export_to() { python3 "$REPO/bin/connections.py" export "$2" > "$1"; }

# pairs <file>: the NAME=value pairs of an export, one NAME per line.
pair_names() { tr '\0' '\n' < "$1" | sed -n 's/^\(CI_SANDBOX_CONN_[A-Z_]*\)=.*/\1/p'; }

# import_pairs <file>: exports the NUL-separated pairs, as the pipeline loop
# hands them to a job's container.
import_pairs() {
  local pair
  while IFS= read -r -d '' pair; do
    export "${pair%%=*}=${pair#*=}"
  done < "$1"
}

# handoff_secret / handoff_cert: sets the hand-off variables of interfaces
# §13.3 for a connection named test-conn.
handoff_secret() {
  export CI_SANDBOX_CONN_NAME=test-conn CI_SANDBOX_CONN_TENANT_ID="$TENANT" \
    CI_SANDBOX_CONN_CLIENT_ID="$CLIENT" CI_SANDBOX_CONN_SUBSCRIPTION_ID="$SUB" \
    CI_SANDBOX_CONN_CLIENT_SECRET="${1:-$SECRET}"
}
handoff_cert() {
  export CI_SANDBOX_CONN_NAME=test-conn CI_SANDBOX_CONN_TENANT_ID="$TENANT" \
    CI_SANDBOX_CONN_CLIENT_ID="$CLIENT" CI_SANDBOX_CONN_SUBSCRIPTION_ID="$SUB" \
    CI_SANDBOX_CONN_CERT_PEM="$PEM"
}

# run_login [FAKE_AZ mode]: runs container-login.sh in a throwaway ubuntu:26.04
# container (no network, removed afterwards) with the hand-off variables set
# in this shell, passed by name only. Leaves the recording in $REC.
run_login() {
  require_docker
  local box="$BATS_TEST_TMPDIR/box"
  REC="$BATS_TEST_TMPDIR/rec"
  rm -rf "$box" "$REC"
  mkdir -p "$box" "$REC"
  cp -r "$REPO_ROOT/sandbox/connections" "$box/conn"
  cp "$(fixture service-connections/fake-az)" "$box/fake-az"
  FAKE_AZ="${1:-ok}"
  export FAKE_AZ
  tar -C "$box" -c -f - . |
    docker run -i --rm --network none --memory 256m \
      -e CI_SANDBOX_CONN_NAME -e CI_SANDBOX_CONN_TENANT_ID -e CI_SANDBOX_CONN_CLIENT_ID \
      -e CI_SANDBOX_CONN_CLIENT_SECRET -e CI_SANDBOX_CONN_CERT_PEM \
      -e CI_SANDBOX_CONN_SUBSCRIPTION_ID -e FAKE_AZ \
      ubuntu:26.04 bash -c "$(cat "$(fixture service-connections/container-login.sh)")" |
    tar -x -f - -C "$REC"
}

# az_call <n>: the arguments of the fake az's n-th call (1-based), one per line.
az_call() { awk -v n="$1" '$0 == "--end--" { i++; next } i == n - 1' "$REC/az-args"; }

# --- connections.py check ---------------------------------------------------

@test "A1: check exits 0 for a valid connection with a client secret, and with a certificate path" {
  conn_repo
  write_secret with-secret
  write_cert with-cert
  run --separate-stderr conns check with-secret
  assert_success
  assert_output ""
  run --separate-stderr conns check with-cert
  assert_success
  assert_output ""
  run --separate-stderr conns check with-secret with-cert
  assert_success
}

@test "A2: check exits 4 naming a connection with no file, and lists the connections that do exist" {
  conn_repo
  write_secret alpha
  write_cert beta
  run conns check gamma
  assert_failure 4
  assert_output --partial "connections:"
  assert_output --partial "gamma"
  assert_output --partial "alpha"
  assert_output --partial "beta"
}

@test "A3: check exits 4 naming the field for a missing or empty field, both or neither credential, or any other key" {
  conn_repo
  local t="TENANT_ID=$TENANT" c="CLIENT_ID=$CLIENT" s="SUBSCRIPTION_ID=$SUB" k="CLIENT_SECRET=$SECRET"
  local p="CERTIFICATE_PATH=$PEM_FILE"
  local -a names=(no-tenant no-client no-sub empty-tenant both neither extra type)
  local -a fields=(TENANT_ID CLIENT_ID SUBSCRIPTION_ID TENANT_ID "CLIENT_SECRET" "CLIENT_SECRET" COLOR TYPE)
  write_raw no-tenant "$c"$'\n'"$k"$'\n'"$s"$'\n'
  write_raw no-client "$t"$'\n'"$k"$'\n'"$s"$'\n'
  write_raw no-sub "$t"$'\n'"$c"$'\n'"$k"$'\n'
  write_raw empty-tenant "TENANT_ID="$'\n'"$c"$'\n'"$k"$'\n'"$s"$'\n'
  write_raw both "$t"$'\n'"$c"$'\n'"$k"$'\n'"$p"$'\n'"$s"$'\n'
  write_raw neither "$t"$'\n'"$c"$'\n'"$s"$'\n'
  write_raw extra "$t"$'\n'"$c"$'\n'"$k"$'\n'"$s"$'\n'"COLOR=blue"$'\n'
  write_raw type "TYPE=azure"$'\n'"$t"$'\n'"$c"$'\n'"$k"$'\n'"$s"$'\n'
  local i
  for i in "${!names[@]}"; do
    run conns check "${names[$i]}"
    assert_failure 4
    assert_output --partial "connections: ${names[$i]}"
    assert_output --partial "${fields[$i]}"
  done
  # both and neither name the two credential fields
  run conns check both
  assert_output --partial "CERTIFICATE_PATH"
  run conns check neither
  assert_output --partial "CERTIFICATE_PATH"
}

@test "A4: check exits 4 naming each sign-in host the allowlist doesn't cover, says to add it, and never edits the allowlist" {
  conn_repo allowlist-other.txt
  write_secret dev
  local before
  before="$(cat "$REPO/network/allowlist.txt")"
  run conns check dev
  assert_failure 4
  assert_output --partial "login.microsoftonline.com"
  assert_output --partial "management.azure.com"
  assert_output --partial "add"
  assert_output --partial "network/allowlist.txt"
  [[ "$(cat "$REPO/network/allowlist.txt")" == "$before" ]]
  # leading-dot entries for the parent domains cover the hosts
  cp "$(fixture service-connections/allowlist-parent.txt)" "$REPO/network/allowlist.txt"
  run conns check dev
  assert_success
  # a missing allowlist covers nothing
  rm "$REPO/network/allowlist.txt"
  run conns check dev
  assert_failure 4
  assert_output --partial "login.microsoftonline.com"
  assert_file_not_exists "$REPO/network/allowlist.txt"
}

@test "A5: check reports every problem across all the names, and exits 2 with no name" {
  conn_repo
  write_secret a
  run conns check a b
  assert_failure 4
  assert_output --partial "connections: b"
  refute_output --partial "connections: a"
  write_raw bad1 "TENANT_ID=$TENANT"$'\n'
  write_raw bad2 "CLIENT_ID=$CLIENT"$'\n'
  run conns check bad1 bad2
  assert_failure 4
  assert_output --partial "connections: bad1"
  assert_output --partial "connections: bad2"
  run conns check
  assert_failure 2
}

# --- connections.py export --------------------------------------------------

@test "A6: export prints exactly the hand-off variables the connection sets, NUL-separated, with the PEM content for a certificate" {
  conn_repo
  write_secret with-secret
  write_cert with-cert
  local out="$BATS_TEST_TMPDIR/out"
  export_to "$out" with-secret
  run pair_names "$out"
  assert_output "$(printf '%s\n' CI_SANDBOX_CONN_NAME CI_SANDBOX_CONN_TENANT_ID CI_SANDBOX_CONN_CLIENT_ID CI_SANDBOX_CONN_CLIENT_SECRET CI_SANDBOX_CONN_SUBSCRIPTION_ID)"
  (
    import_pairs "$out"
    [[ "$CI_SANDBOX_CONN_NAME" == with-secret ]]
    [[ "$CI_SANDBOX_CONN_TENANT_ID" == "$TENANT" ]]
    [[ "$CI_SANDBOX_CONN_CLIENT_ID" == "$CLIENT" ]]
    [[ "$CI_SANDBOX_CONN_CLIENT_SECRET" == "$SECRET" ]]
    [[ "$CI_SANDBOX_CONN_SUBSCRIPTION_ID" == "$SUB" ]]
  )
  export_to "$out" with-cert
  run pair_names "$out"
  assert_output "$(printf '%s\n' CI_SANDBOX_CONN_NAME CI_SANDBOX_CONN_TENANT_ID CI_SANDBOX_CONN_CLIENT_ID CI_SANDBOX_CONN_CERT_PEM CI_SANDBOX_CONN_SUBSCRIPTION_ID)"
  (
    import_pairs "$out"
    [[ "$CI_SANDBOX_CONN_CERT_PEM" == "$PEM" ]]
  )
  run grep -c "$PEM_FILE" "$out"
  assert_output 0
  # export of a connection that fails check prints nothing and exits 4
  run --separate-stderr conns export missing
  assert_failure 4
  assert_output ""
}

@test "A7: connections.py writes no files and never shows a secret on stderr or in its messages" {
  conn_repo allowlist-other.txt
  export HOME="$BATS_TEST_TMPDIR/home"
  mkdir -p "$HOME"
  touch "$BATS_TEST_TMPDIR/marker"
  sleep 1
  write_secret ok
  write_raw extra "TENANT_ID=$TENANT"$'\n'"CLIENT_ID=$CLIENT"$'\n'"CLIENT_SECRET=$SECRET"$'\n'"SUBSCRIPTION_ID=$SUB"$'\n'"OTHER=$SECRET"$'\n'
  write_raw noeq "TENANT_ID=$TENANT"$'\n'"$SECRET"$'\n'
  write_raw dup "CLIENT_SECRET=$SECRET"$'\n'"CLIENT_SECRET=$SECRET-2"$'\n'"TENANT_ID=$TENANT"$'\n'
  touch "$BATS_TEST_TMPDIR/marker"
  local n
  for n in ok extra noeq dup; do
    run --separate-stderr conns check "$n"
    assert_failure 4
    [[ "$stderr" != *"$SECRET"* ]] || fail "stderr of check $n shows the secret: $stderr"
    [[ "$output" != *"$SECRET"* ]] || fail "stdout of check $n shows the secret"
    run --separate-stderr conns export "$n"
    assert_failure 4
    [[ "$stderr" != *"$SECRET"* ]] || fail "stderr of export $n shows the secret: $stderr"
  done
  cp "$(fixture service-connections/allowlist-azure.txt)" "$REPO/network/allowlist.txt"
  touch "$BATS_TEST_TMPDIR/marker"
  sleep 1
  conns check ok
  conns export ok > /dev/null
  run find "$REPO" "$CI_SANDBOX_CONNECTIONS_DIR" "$HOME" -newer "$BATS_TEST_TMPDIR/marker"
  assert_output ""
}

# --- env.sh -----------------------------------------------------------------

@test "A8: env.sh exports the step variables and unsets every CI_SANDBOX_CONN_* variable except NAME and CERT_PEM" {
  run env -i PATH="$PATH" ENV_SH="$ENV_SH" TENANT="$TENANT" CLIENT="$CLIENT" SUB="$SUB" SECRET="$SECRET" bash -c '
    set -euo pipefail
    export CI_SANDBOX_CONN_NAME=test-conn CI_SANDBOX_CONN_TENANT_ID="$TENANT" CI_SANDBOX_CONN_CLIENT_ID="$CLIENT" \
      CI_SANDBOX_CONN_SUBSCRIPTION_ID="$SUB" CI_SANDBOX_CONN_CLIENT_SECRET="$SECRET"
    source "$ENV_SH"
    [[ "$(printenv servicePrincipalId)" == "$CLIENT" ]]
    [[ "$(printenv servicePrincipalKey)" == "$SECRET" ]]
    [[ "$(printenv tenantId)" == "$TENANT" ]]
    [[ "$(printenv subscriptionId)" == "$SUB" ]]
    [[ -z "${servicePrincipalCertificatePath+x}" ]]
    compgen -e | grep "^CI_SANDBOX_CONN_" | sort | tr "\n" " "'
  assert_success
  assert_output "CI_SANDBOX_CONN_NAME "
  run env -i PATH="$PATH" ENV_SH="$ENV_SH" TENANT="$TENANT" CLIENT="$CLIENT" SUB="$SUB" PEM="$PEM" bash -c '
    set -euo pipefail
    export CI_SANDBOX_CONN_NAME=test-conn CI_SANDBOX_CONN_TENANT_ID="$TENANT" CI_SANDBOX_CONN_CLIENT_ID="$CLIENT" \
      CI_SANDBOX_CONN_SUBSCRIPTION_ID="$SUB" CI_SANDBOX_CONN_CERT_PEM="$PEM"
    source "$ENV_SH"
    [[ "$(printenv servicePrincipalId)" == "$CLIENT" ]]
    [[ "$(printenv servicePrincipalCertificatePath)" == /dev/shm/* ]]
    [[ "$(printenv servicePrincipalCertificatePath)" != /__w/* ]]
    [[ -z "${servicePrincipalKey+x}" ]]
    [[ "$(printenv tenantId)" == "$TENANT" ]]
    [[ "$(printenv subscriptionId)" == "$SUB" ]]
    [[ "$CI_SANDBOX_CONN_CERT_PEM" == "$PEM" ]]
    compgen -e | grep "^CI_SANDBOX_CONN_" | sort | tr "\n" " "'
  assert_success
  assert_output "CI_SANDBOX_CONN_CERT_PEM CI_SANDBOX_CONN_NAME "
}

@test "A9: with no CI_SANDBOX_CONN_* variable set, sourcing env.sh sets no step variable" {
  run env -i PATH="$PATH" ENV_SH="$ENV_SH" bash -c '
    set -euo pipefail
    source "$ENV_SH"
    for v in servicePrincipalId servicePrincipalKey servicePrincipalCertificatePath tenantId subscriptionId; do
      [[ -z "${!v+x}" ]] || echo "set: $v"
    done
    echo done'
  assert_success
  assert_output "done"
  assert_file_exists "$ENV_SH"
}

# --- login.sh (in a throwaway container) ------------------------------------

# bats test_tags=docker
@test "A10: login.sh signs in with the client secret in a file, never on the command line, then sets the subscription" {
  handoff_secret
  run_login
  run cat "$REC/rc"
  assert_output 0
  run az_call 1
  assert_line --index 0 login
  assert_line --index 1 --service-principal
  assert_output --partial "$(printf -- '--username\n%s' "$CLIENT")"
  assert_output --partial "$(printf -- '--tenant\n%s' "$TENANT")"
  refute_output --partial "$SECRET"
  run cat "$REC/secret-received"
  assert_output "$SECRET"
  run az_call 2
  assert_output "$(printf 'account\nset\n--subscription\n%s' "$SUB")"
  # the secret file is gone once the sign-in is over
  run cat "$REC/shm-files"
  assert_output ""
}

# bats test_tags=docker
@test "A11: with a certificate, login.sh writes the PEM to a vsts-owned 0600 file under /dev/shm and servicePrincipalCertificatePath names it" {
  handoff_cert
  run_login
  run cat "$REC/rc"
  assert_output 0
  run cat "$REC/cert-stat"
  assert_output "600 vsts"
  run cat "$REC/cert-path"
  assert_output --regexp '^/dev/shm/'
  refute_output --regexp '^/__w/'
  local path="$output"
  run cat "$REC/cert-var"
  assert_output "$path"
  run cat "$REC/cert-received"
  assert_output "$(printf '%s' "$PEM")"
  run az_call 1
  assert_output --partial "$(printf -- '--certificate\n%s' "$path")"
  assert_output --partial "$(printf -- '--username\n%s' "$CLIENT")"
  run az_call 2
  assert_output "$(printf 'account\nset\n--subscription\n%s' "$SUB")"
}

# bats test_tags=docker
@test "A12: login.sh exits 4 saying how to get az when az isn't installed" {
  handoff_secret
  run_login missing
  run cat "$REC/rc"
  assert_output 4
  run cat "$REC/out"
  assert_output "connections: az is not installed (build the image with INSTALL_AZCLI=true)"
}

# bats test_tags=docker
@test "A13: login.sh exits 4 naming the connection when az login fails, and prints no secret" {
  handoff_secret
  run_login fail
  run cat "$REC/rc"
  assert_output 4
  run cat "$REC/out"
  assert_output --partial "connections: sign-in failed for test-conn"
  refute_output --partial "$SECRET"
  # no account set after a failed sign-in
  run az_call 2
  assert_output ""
}

# --- masking, lint and the test helper ----------------------------------------

@test "A14: the masking list in interfaces §13.5 names every variable that carries a secret" {
  conn_repo
  local listed
  listed="$(awk '/^### 13\.5/{on=1; next} /^#/{on=0} on' "$REPO_ROOT/docs/specs/interfaces.md" |
    grep -o '`[A-Za-z_][A-Za-z0-9_]*`' | tr -d '`' | sort -u)"
  [[ -n "$listed" ]] || fail "no variable names found in interfaces §13.5"
  local -a carriers=()
  local out="$BATS_TEST_TMPDIR/out" pair v
  write_secret with-secret
  write_cert with-cert
  for n in with-secret with-cert; do
    export_to "$out" "$n"
    while IFS= read -r -d '' pair; do
      [[ "${pair#*=}" == *"$SECRET"* || "${pair#*=}" == *"BEGIN"* ]] && carriers+=("${pair%%=*}")
    done < "$out"
    while IFS= read -r v; do
      carriers+=("$v")
    done < <(env -i PATH="$PATH" ENV_SH="$ENV_SH" OUT="$out" SECRET="$SECRET" bash -c '
      set -euo pipefail
      secret="$SECRET"
      unset SECRET
      while IFS= read -r -d "" pair; do export "${pair%%=*}=${pair#*=}"; done < "$OUT"
      source "$ENV_SH"
      for v in $(compgen -e); do
        [[ "${!v}" == *"$secret"* || "${!v}" == *BEGIN* ]] && echo "$v"
      done; true')
  done
  (( ${#carriers[@]} >= 3 )) || fail "expected at least three secret carriers, found: ${carriers[*]}"
  for v in "${carriers[@]}"; do
    grep -qx "$v" <<< "$listed" || fail "$v carries a secret but isn't in the masking list of interfaces §13.5 (listed: $listed)"
  done
  grep -qx servicePrincipalKey <<< "$listed"
}

@test "A15: every shell file in sandbox/connections passes ShellCheck" {
  assert_file_exists "$ENV_SH"
  assert_file_exists "$LOGIN_SH"
  local -a files=()
  mapfile -t files < <(find "$REPO_ROOT/sandbox/connections" -type f -name '*.sh')
  run shellcheck -x "${files[@]}"
  assert_success
  run head -n 1 "$LOGIN_SH"
  assert_output "#!/usr/bin/env bash"
  [[ -x "$LOGIN_SH" ]]
}

# inner_bats: runs the inner require-connection test in a throwaway repository
# with this spec's files and the test allowlist.
inner_bats() {
  local repo
  repo="$(make_repo AGENTS.md bin/connections.py tests/helpers/common.bash tests/helpers/connections.bash \
    tests/fixtures/service-connections/require-connection.bats)"
  [[ -e "$repo/node_modules" ]] || ln -s "$REPO_ROOT/node_modules" "$repo/node_modules"
  mkdir -p "$repo/network"
  cp "$(fixture service-connections/allowlist-azure.txt)" "$repo/network/allowlist.txt"
  run "$REPO_ROOT/node_modules/.bin/bats" "$repo/tests/fixtures/service-connections/require-connection.bats"
}

@test "A16: require_connection skips as unverified when unset, runs the test with a valid connection, and fails it with check's messages otherwise" {
  write_secret valid
  write_raw invalid "TENANT_ID=$TENANT"$'\n'
  unset CI_SANDBOX_TEST_CONNECTION
  inner_bats
  assert_success
  assert_output --partial "# skip no test connection (set CI_SANDBOX_TEST_CONNECTION), so this test is UNVERIFIED"
  CI_SANDBOX_TEST_CONNECTION="" inner_bats
  assert_success
  assert_output --partial "UNVERIFIED"
  CI_SANDBOX_TEST_CONNECTION=valid inner_bats
  assert_success
  refute_output --partial "skip"
  assert_output --partial "ok 1"
  CI_SANDBOX_TEST_CONNECTION=missing-one inner_bats
  assert_failure
  refute_output --partial "skip"
  assert_output --partial "connections: missing-one"
  CI_SANDBOX_TEST_CONNECTION=invalid inner_bats
  assert_failure
  refute_output --partial "skip"
  assert_output --partial "connections: invalid"
  assert_output --partial "CLIENT_ID"
}

# --- stress cases -------------------------------------------------------------

@test "S1: a secret with = # quotes \$ spaces or a newline survives export, the import and env.sh unchanged" {
  conn_repo
  local nasty="a=b#c'd\"e\$HOME f  g\$(echo x)\`id\`=="
  write_secret nasty "$nasty"
  local out="$BATS_TEST_TMPDIR/out"
  export_to "$out" nasty
  run env -i PATH="$PATH" ENV_SH="$ENV_SH" OUT="$out" bash -c '
    set -euo pipefail
    while IFS= read -r -d "" pair; do export "${pair%%=*}=${pair#*=}"; done < "$OUT"
    source "$ENV_SH"
    printf "%s" "$servicePrincipalKey"'
  assert_success
  assert_output "$nasty"
  # a newline can't be in a connection file line, so it is checked through
  # env.sh directly, and through the certificate's PEM content
  local multi=$'line one\nline two'
  run env -i PATH="$PATH" ENV_SH="$ENV_SH" CI_SANDBOX_CONN_NAME=x CI_SANDBOX_CONN_TENANT_ID="$TENANT" \
    CI_SANDBOX_CONN_CLIENT_ID="$CLIENT" CI_SANDBOX_CONN_SUBSCRIPTION_ID="$SUB" CI_SANDBOX_CONN_CLIENT_SECRET="$multi" \
    bash -c 'set -euo pipefail; source "$ENV_SH"; printf "%s" "$servicePrincipalKey"'
  assert_success
  assert_output "$multi"
  write_cert with-cert
  export_to "$out" with-cert
  (
    import_pairs "$out"
    [[ "$CI_SANDBOX_CONN_CERT_PEM" == "$PEM" ]]
  )
}

@test "S2: a connection file with CRLF line endings, comments and blank lines parses" {
  conn_repo
  write_raw crlf "# a comment"$'\r\n'$'\r\n'"TENANT_ID=$TENANT"$'\r\n'"   "$'\r\n'"  # indented comment"$'\r\n'"CLIENT_ID=$CLIENT"$'\r\n'"CLIENT_SECRET=$SECRET"$'\r\n'"SUBSCRIPTION_ID=$SUB"$'\r\n'
  run conns check crlf
  assert_success
  local out="$BATS_TEST_TMPDIR/out"
  export_to "$out" crlf
  (
    import_pairs "$out"
    [[ "$CI_SANDBOX_CONN_TENANT_ID" == "$TENANT" ]]
    [[ "$CI_SANDBOX_CONN_CLIENT_SECRET" == "$SECRET" ]]
    [[ "$CI_SANDBOX_CONN_SUBSCRIPTION_ID" == "$SUB" ]]
  )
}

@test "S3: a connection name with /, .. or a leading - is refused with exit 2" {
  conn_repo
  write_secret ok
  mkdir -p "$BATS_TEST_TMPDIR/outside"
  write_secret ../outside/escape
  local n
  for n in "../outside/escape" "a/b" ".." "../ok" "-ok" "--help"; do
    run conns check "$n"
    assert_failure 2
    assert_output --partial "connections: '$n' is not a valid connection name"
    run conns export "$n"
    assert_failure 2
    assert_output --partial "connections: '$n' is not a valid connection name"
    run conns check ok "$n"
    assert_failure 2
  done
}

@test "S4: a connection file readable by other users makes check warn on stderr, but still pass" {
  conn_repo
  write_secret open
  chmod 644 "$CI_SANDBOX_CONNECTIONS_DIR/open.env"
  run --separate-stderr conns check open
  assert_success
  assert_output ""
  [[ "$stderr" == *"open"* && "$stderr" == *"readable by other users"* ]] || fail "no warning: $stderr"
  write_secret closed
  run --separate-stderr conns check closed
  assert_success
  [[ -z "$stderr" ]] || fail "unexpected warning: $stderr"
}

# bats test_tags=docker
@test "S5: the fake az's arguments and environment, and the process list during login.sh, hold no secret" {
  handoff_secret
  run_login
  run cat "$REC/rc"
  assert_output 0
  local f
  for f in az-args az-env ps; do
    assert_file_exists "$REC/$f"
    run grep -cF -- "$SECRET" "$REC/$f"
    assert_output 0
  done
  handoff_cert
  unset CI_SANDBOX_CONN_CLIENT_SECRET
  run_login
  run cat "$REC/rc"
  assert_output 0
  local line
  for f in az-args az-env ps; do
    while IFS= read -r line; do
      [[ "$line" == -----* || -z "$line" ]] && continue
      run grep -cF -- "$line" "$REC/$f"
      assert_output 0
    done <<< "$PEM"
  done
}

@test "S6: two exports, one with a secret and one with a certificate, each print only their own values" {
  conn_repo
  local f="$CI_SANDBOX_CONNECTIONS_DIR/other.env"
  printf 'TENANT_ID=%s\nCLIENT_ID=%s\nCERTIFICATE_PATH=%s\nSUBSCRIPTION_ID=%s\n' \
    44444444-4444-4444-4444-444444444444 55555555-5555-5555-5555-555555555555 "$PEM_FILE" \
    66666666-6666-6666-6666-666666666666 > "$f"
  chmod 600 "$f"
  write_secret mine
  local a="$BATS_TEST_TMPDIR/a" b="$BATS_TEST_TMPDIR/b"
  export_to "$a" mine
  export_to "$b" other
  run tr '\0' '\n' < "$a"
  refute_output --partial 4444
  refute_output --partial 5555
  refute_output --partial 6666
  refute_output --partial BEGIN
  refute_output --partial other
  run tr '\0' '\n' < "$b"
  refute_output --partial "$TENANT"
  refute_output --partial "$CLIENT"
  refute_output --partial "$SUB"
  refute_output --partial "$SECRET"
  refute_output --partial mine
  assert_output --partial "CI_SANDBOX_CONN_NAME=other"
}

# bats test_tags=docker,network
@test "S7: real sign-in: the mapped job's az account show prints the subscription and the unmapped job is signed out" {
  # the real connection lives in the user's connections folder, not the test one
  export CI_SANDBOX_CONNECTIONS_DIR="$REAL_CONNECTIONS_DIR"
  require_connection
  require_docker
  local dir="$REAL_CONNECTIONS_DIR" sub map="$BATS_TEST_TMPDIR/connections.map"
  sub="$(sed -n 's/^SUBSCRIPTION_ID=//p' "$dir/$CI_SANDBOX_TEST_CONNECTION.env" | tr -d '\r')"
  printf 'Azure.SignedIn=%s\n' "$CI_SANDBOX_TEST_CONNECTION" > "$map"
  run "$REPO_ROOT/bin/run-sandbox" --connections "$map" pipeline "$(fixture service-connections/two-jobs.full.yml)"
  assert_success
  assert_output --partial "$sub"
  assert_output --partial "signed out as expected"
}
