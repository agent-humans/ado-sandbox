# Service connections

Status: Draft   Wave: 1   Depends on: shared-files, interfaces §4, interfaces §13

## Goal

Give a run a local stand-in for an ADO service connection, so `bash:` and `script:` steps that call `az` run already signed in, as they would after `AzureCLI@2` with `addSpnToEnvironment: true`. Connections are defined on the host, outside the repository; the run names one with `--connection <name>`; each job's container signs in as the step user before its first step, and exposes the service principal to steps as environment variables. Tasks stay unsupported: hard requirement 6 is unchanged, and no `task:` step is ever run or emulated ([0056](../decisions/0056-local-service-connections-for-az.md), Proposed).

## Scope

In:

- `bin/connections.py`, the host-side loader: finds a connection file by name, parses and validates it (interfaces §13.1), checks that the allowlist covers the sign-in hosts, and prints the hand-off variables for the wrapper (interfaces §13.2).
- `sandbox/connections/env.sh`, sourced by the entry point, which maps the hand-off variables to the step variables (interfaces §13.3) and removes the hand-off variables.
- `sandbox/connections/login.sh`, run as `vsts` by the entry point before the job runner: `az login --service-principal`, then `az account set --subscription`.
- The masking rule's list of secret variable names (interfaces §13.4), which runner-exec applies.
- A connection file `type` field, so the format can hold other connection types later. Only `azure` is built.
- Tests with a fake `az` on `PATH` that records its arguments, the same way host-wrapper's tests use a fake `docker`, so this spec needs neither the real Azure CLI nor Docker networking.

Out: parsing `--connection` (host-wrapper); calling the login hook from the entry point (sandbox-image); passing the hand-off variables through `compose.yaml` (compose-network); masking step output (runner-exec); installing `az` (toolchain-args, `INSTALL_AZCLI`); any `task:` step, including `AzureCLI@2` (HR6, [0012](../decisions/0012-bash-only-steps.md)); adding hosts to the allowlist.

## Owns

- `bin/connections.py`
- `sandbox/connections/**`
- `tests/service-connections-test.bats`
- `tests/fixtures/service-connections/**`

## Interface

- Connection files, hand-off variables, step variables and the masking rule: interfaces §13. Exit codes: interfaces §4.
- `python3 bin/connections.py check <name>`: exits 0 when the connection exists, is valid and the allowlist covers its sign-in hosts; otherwise exits 4 with one `connections:` line per problem on stderr. Prints nothing on stdout.
- `python3 bin/connections.py export <name>`: as `check`, then prints the hand-off variables on stdout as NUL-separated `NAME=value` pairs, for the wrapper to export into its own environment. Values never go on a command line.
- `sandbox/connections/login.sh` exits 0 after a successful sign-in, and 4 with a `connections:` message when `az` is missing or the sign-in fails. It never prints a secret.
- The connections folder is `$CI_SANDBOX_CONNECTIONS_DIR`, or else `~/.ci-sandbox/connections/`. Tests set `CI_SANDBOX_CONNECTIONS_DIR` to a temporary folder.

## Acceptance

1. `connections.py check <name>` exits 0 for a valid `azure` connection file `<name>.env` with a client secret, and for one with a certificate path.
2. `check` exits 4 naming the connection when `<name>.env` doesn't exist, and lists the connections that do.
3. `check` exits 4 naming the field when a required field is missing or empty, when both or neither of `CLIENT_SECRET` and `CERTIFICATE_PATH` are set, or when `TYPE` isn't `azure`.
4. `check` exits 4 naming each host when `login.microsoftonline.com` or `management.azure.com` isn't covered by `network/allowlist.txt` (an exact entry, or a leading-dot entry for a parent domain), and tells the user to add it; it never edits the allowlist.
5. `export` prints exactly the hand-off variables of interfaces §13.2, NUL-separated; a certificate's PEM content is in `CI_SANDBOX_CONN_CERT_PEM`, not its host path.
6. No secret value appears in any file `connections.py` writes, in its stderr, or in its exit message; it writes no files.
7. With the hand-off variables set, `env.sh` exports `servicePrincipalId`, `servicePrincipalKey` (or `servicePrincipalCertificatePath`), `tenantId` and `subscriptionId`, and unsets every `CI_SANDBOX_CONN_*` variable.
8. `login.sh` with a fake `az` calls `az login --service-principal --username <client id> --tenant <tenant id>` with the secret passed through the environment or a file, never as a command-line argument, then `az account set --subscription <subscription id>`.
9. With a certificate, `login.sh` writes the PEM to a file under `/dev/shm` (mode 0600, owned by `vsts`), passes that path to `az login --certificate`, and `servicePrincipalCertificatePath` names it; the file is never under `/__w/`.
10. `login.sh` exits 4 with `connections: az is not installed (build the image with INSTALL_AZCLI=true)` when `az` isn't on `PATH`.
11. `login.sh` exits 4 with `connections: sign-in failed for <name>` when `az login` fails, and prints no secret.
12. The masking list in interfaces §13.4 names every secret the connection carries, and `tests/service-connections-test.bats` checks that it matches the variables `env.sh` exports.
13. Every shell file in `sandbox/connections/` passes `scripts/check-shell.sh`.

## Stress cases

1. A secret containing `=`, `'`, `"`, `$`, spaces or a newline survives `export`, the wrapper's import and `env.sh` unchanged.
2. A connection file with CRLF line endings, comments and blank lines parses.
3. A connection name with `/`, `..` or a leading `-` is refused with exit 2, so it can't escape the connections folder or look like an option.
4. A connection file readable by other users makes `check` warn on stderr, but still pass.
5. The fake `az`'s recorded arguments and environment, and the process list during `login.sh`, contain no secret value.
6. **Real sign-in (optional, Docker- and network-tagged):** with an image built with `INSTALL_AZCLI=true` (toolchain-args), the real allowlist covering the sign-in hosts, and a test connection named by `CI_SANDBOX_TEST_CONNECTION`, a `bash:` step's `az account show` prints the connection's subscription. It is skipped unless a test connection is configured (Open 4). It is not a dependency edge: this spec still depends only on shared-files.

## Decisions

- [0012](../decisions/0012-bash-only-steps.md)
- [0043](../decisions/0043-single-allowlist-file.md)
- [0038](../decisions/0038-fresh-container-per-job.md)
- [0056](../decisions/0056-local-service-connections-for-az.md) (Proposed)

## Open

1. **Credential source.** A service principal file on the host (recommended, as written above), reusing the owner's own `az login` by mounting the token cache read-only, or both?
2. **Connections per run.** One connection per run, with `--connection <name>` (recommended, as written above), or a mapping file that names a connection per job?
3. **Connection types.** A format that allows other types, with only `azure` built (recommended, as written above), or Azure only?
4. **Skipping the real sign-in test.** Only `require_docker` and `require_windows` may skip tests today. May stress case 6 add a `require_connection` skip, used only when `CI_SANDBOX_TEST_CONNECTION` is unset?
