#!/usr/bin/env bats
# Inner test for tests/service-connections-test.bats Acceptance 16: run by
# the outer test inside a throwaway repository, to see how require_connection
# makes a test skip, run or fail. Not named *-test.bats, so run-all.sh never
# runs it on its own.

setup() {
  load ../../helpers/common
  load ../../helpers/connections
}

@test "a test that needs a real Azure sign-in" {
  require_connection
  echo "the test body ran" >&3
}
