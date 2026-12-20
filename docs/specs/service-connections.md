# Service connections

Status: Ready   Wave: 1   Depends on: shared-files, interfaces §4, interfaces §13

## Goal

Give each job a local stand-in for an ADO service connection, so `bash:` and `script:` steps that call `az` run already signed in, as they would after `AzureCLI@2` with `addSpnToEnvironment: true`. Connections are Azure service principals, one file each, kept on the host outside the repository. A mapping file, passed with `run-sandbox --connections <file>`, names the connection for each job by its planned job id, including matrix and parallel copies. Each mapped job signs in as the step user in its own fresh container before its first step, and its steps get the service principal as environment variables; a job with no mapping doesn't sign in, and its steps see no Azure variables.

The mapping file is the only link between jobs and connections. The pipeline's own `azureSubscription:` values can't be matched, because they sit in `task:` inputs and every task is rejected before anything runs. Tasks stay unsupported: hard requirement 6 is unchanged, and no `task:` step is ever run or emulated ([0056](../decisions/0056-local-service-connections-for-az.md)).

## Scope

In:

- `bin/connections.py`, the host-side loader: finds each named connection file, parses and validates it (interfaces §13.1), checks that the allowlist covers the sign-in hosts, and prints one connection's hand-off variables for the pipeline loop (interfaces §13.3).
- `sandbox/connections/env.sh`, sourced by the entry point, which maps the hand-off variables to the step variables (interfaces §13.4) and removes the hand-off variables.
- `sandbox/connections/login.sh`, run as `vsts` by the entry point before the job runner: `az login --service-principal`, then `az account set --subscription`.
- The masking rule's list of secret variable names (interfaces §13.5), which runner-exec applies.
- Tests with a fake `az` on `PATH` that records its arguments, the same way host-wrapper's tests use a fake `docker`, so this spec needs neither the real Azure CLI nor Docker networking.
- `tests/helpers/connections.bash`, which provides the `require_connection` skip ([0056](../decisions/0056-local-service-connections-for-az.md); the owner accepted the skip on 2026-12-13), for this spec's real sign-in test and for pipeline-mode's run of `synthetic-azure-bash` (fixtures).

Out: parsing `--connections` (host-wrapper); parsing the mapping file and matching its keys to planned jobs, including matrix and parallel copies (runner-plan, interfaces §13.2); checking every mapped connection before the first job and handing each job its own connection (pipeline-mode, interfaces §13.3); calling the login hook from the entry point (sandbox-image); passing the hand-off variables through `compose.yaml` (compose-network); masking step output (runner-exec); installing `az` (toolchain-args, `INSTALL_AZCLI`); any `task:` step, including `AzureCLI@2` (HR6, [0012](../decisions/0012-bash-only-steps.md)); adding hosts to the allowlist; any credential source other than a service principal file, including the user's own `az login` or token cache; any connection type other than Azure.

## Owns

- `bin/connections.py`
- `sandbox/connections/**`
- `tests/service-connections-test.bats`
- `tests/fixtures/service-connections/**`
- `tests/helpers/connections.bash`

## Interface

- Connection files, the mapping file, hand-off variables, step variables and the masking rule: interfaces §13. Exit codes: interfaces §4.
- `python3 bin/connections.py check <name>...`: exits 0 when every named connection exists, is valid and the allowlist covers its sign-in hosts; otherwise exits 4 with one `connections:` line per problem, across all the names, on stderr. With no name it exits 2. Prints nothing on stdout. pipeline-mode runs it once, before the first job, with every distinct connection the plan names.
- `python3 bin/connections.py export <name>`: as `check <name>`, then prints that connection's hand-off variables on stdout as NUL-separated `NAME=value` pairs. pipeline-mode runs it for each mapped job and puts the pairs in that job's `docker compose run` environment only. Values never go on a command line.
- `sandbox/connections/login.sh` exits 0 after a successful sign-in, and 4 with a `connections:` message when `az` is missing or the sign-in fails. It never prints a secret.
- `require_connection` (in `tests/helpers/connections.bash`, loaded after `helpers/common`): when `CI_SANDBOX_TEST_CONNECTION` is unset or empty, it skips the test with `skip "no test connection (set CI_SANDBOX_TEST_CONNECTION), so this test is UNVERIFIED"`; when it is set, it runs `bin/connections.py check "$CI_SANDBOX_TEST_CONNECTION"` and fails the test, never skips it, if that fails. It is the only skip besides `require_docker` and `require_windows` (test-first skill, architecture §4.5), and only tests that need a real Azure sign-in use it.
- The connections folder is `$CI_SANDBOX_CONNECTIONS_DIR`, or else `~/.ci-sandbox/connections/`. Tests set `CI_SANDBOX_CONNECTIONS_DIR` to a temporary folder. runner-plan uses the same rule to report a mapped connection with no file (`unknown-connection`).

## Acceptance

1. `connections.py check <name>` exits 0 for a valid connection file `<name>.env` with a client secret, and for one with a certificate path.
2. `check` exits 4 naming the connection when `<name>.env` doesn't exist, and lists the connections that do.
3. `check` exits 4 naming the field when a required field is missing or empty, when both or neither of `CLIENT_SECRET` and `CERTIFICATE_PATH` are set, or when the file has any other key, including `TYPE` (Azure only: the format has no type field).
4. `check` exits 4 naming each host when `login.microsoftonline.com` or `management.azure.com` isn't covered by `network/allowlist.txt` (an exact entry, or a leading-dot entry for a parent domain), and tells the user to add it; it never edits the allowlist.
5. `check a b` with `a` valid and `b` missing exits 4 and reports `b`; with two invalid connections it reports the problems of both; with no name it exits 2.
6. `export` prints exactly the hand-off variables of interfaces §13.3 that the named connection sets, NUL-separated: `CI_SANDBOX_CONN_CLIENT_SECRET` only for a secret, `CI_SANDBOX_CONN_CERT_PEM` only for a certificate, holding its PEM content, not its host path.
7. No secret value appears in any file `connections.py` writes, in its stderr, or in its exit message; it writes no files.
8. With the hand-off variables set, `env.sh` exports `servicePrincipalId`, `servicePrincipalKey` (or `servicePrincipalCertificatePath`), `tenantId` and `subscriptionId`, and unsets every `CI_SANDBOX_CONN_*` variable except `CI_SANDBOX_CONN_NAME` and `CI_SANDBOX_CONN_CERT_PEM`, which `login.sh` uses (interfaces §13.4; the owner's decision, [2026-12-20-env-sh-keeps-login-variables](../decisions/2026-12-20-env-sh-keeps-login-variables.md)).
9. With no `CI_SANDBOX_CONN_*` variable set, sourcing `env.sh` sets none of those step variables, so a job with no mapping sees no Azure variables.
10. `login.sh` with a fake `az` calls `az login --service-principal --username <client id> --tenant <tenant id>` with the secret passed through the environment or a file, never as a command-line argument, then `az account set --subscription <subscription id>`.
11. With a certificate, `login.sh` writes the PEM to a file under `/dev/shm` (mode 0600, owned by `vsts`), passes that path to `az login --certificate`, and `servicePrincipalCertificatePath` names it; the file is never under `/__w/`.
12. `login.sh` exits 4 with `connections: az is not installed (build the image with INSTALL_AZCLI=true)` when `az` isn't on `PATH`.
13. `login.sh` exits 4 with `connections: sign-in failed for <name>` when `az login` fails, and prints no secret.
14. The masking list in interfaces §13.5 names every secret a connection carries, and `tests/service-connections-test.bats` checks that it matches the variables `env.sh` exports.
15. Every shell file in `sandbox/connections/` passes `scripts/check-shell.sh`.
16. `require_connection` skips, with a message that says the test is unverified, when `CI_SANDBOX_TEST_CONNECTION` is unset or empty; with it set to a valid connection it lets the test run; with it set to a missing or invalid connection it fails the test with `connections.py check`'s messages instead of skipping.

## Stress cases

1. A secret containing `=`, `#`, `'`, `"`, `$`, spaces or a newline survives `export`, the pipeline loop's import and `env.sh` unchanged.
2. A connection file with CRLF line endings, comments and blank lines parses.
3. A connection name with `/`, `..` or a leading `-` is refused with exit 2, so it can't escape the connections folder or look like an option.
4. A connection file readable by other users makes `check` warn on stderr, but still pass.
5. The fake `az`'s recorded arguments and environment, and the process list during `login.sh`, contain no secret value.
6. Two `export` calls for two different connections, one with a secret and one with a certificate, each print only their own connection's values.
7. **Real sign-in (optional, Docker- and network-tagged):** with an image built with `INSTALL_AZCLI=true` (toolchain-args), the real allowlist covering the sign-in hosts, a test connection named by `CI_SANDBOX_TEST_CONNECTION`, and a mapping file that maps one of two jobs to it, the mapped job's `az account show` prints the connection's subscription and the other job's `az account show` fails as signed out. It calls `require_connection`, so it is skipped, and unverified, only when `CI_SANDBOX_TEST_CONNECTION` is unset. It is not a dependency edge: this spec still depends only on shared-files.

## Decisions

- [0012](../decisions/0012-bash-only-steps.md)
- [0043](../decisions/0043-single-allowlist-file.md)
- [0038](../decisions/0038-fresh-container-per-job.md)
- [0056](../decisions/0056-local-service-connections-for-az.md) (accepted by the owner on 2026-12-13; the owner answered its credential source, per-job mapping and Azure-only questions on 2026-12-12, and accepted the `require_connection` skip on 2026-12-13)
- [2026-12-20-env-sh-keeps-login-variables](../decisions/2026-12-20-env-sh-keeps-login-variables.md) (the owner's rewording of Acceptance 8, 2026-12-20)

## Open

None.
