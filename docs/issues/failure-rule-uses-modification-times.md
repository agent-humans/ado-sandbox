# The failure rule depends on modification times

Decision [0021](../decisions/0021-failures-are-implementation-failures.md): the failure hook records a failed test run only when an artifact the test covers is newer than the test. A test edited after a failed attempt hides the next failure, fresh checkout times can make artifacts look edited, and piped test runs hide their exit code.
