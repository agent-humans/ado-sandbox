# Service-connection test helpers (service-connections spec, decision 0056).
# Load after helpers/common:  load helpers/common; load helpers/connections

# require_connection: for tests that need a real Azure sign-in only. Skips
# the test when CI_SANDBOX_TEST_CONNECTION is unset or empty: a skipped test
# is UNVERIFIED. When it is set, the connection must pass
# bin/connections.py check (with the real allowlist and the connections
# folder, $CI_SANDBOX_CONNECTIONS_DIR or ~/.ci-sandbox/connections); if it
# doesn't, the test fails with check's messages. It never skips then.
require_connection() {
  if [[ -z "${CI_SANDBOX_TEST_CONNECTION:-}" ]]; then
    skip "no test connection (set CI_SANDBOX_TEST_CONNECTION), so this test is UNVERIFIED"
  fi
  local out
  if ! out="$(python3 "$REPO_ROOT/bin/connections.py" check "$CI_SANDBOX_TEST_CONNECTION" 2>&1)"; then
    fail "require_connection: bin/connections.py check $CI_SANDBOX_TEST_CONNECTION failed:
$out"
  fi
}
