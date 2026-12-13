# 0056. Local service connections for az

- **Date:** 2026-12-12
- **Area:** pipeline
- **Deciders:** Repository owner
- **Supersedes:** none

## Context

Real pipelines often call `az` after an `AzureCLI@2` task has signed in with an ADO service connection. ci-sandbox runs bash steps only, and every `task:` is rejected ([0012](0012-bash-only-steps.md), hard requirement 6), so those pipelines are rewritten as `bash:` steps that call `az` directly. Without a sign-in, those steps fail locally where they pass in ADO. The owner made this a priority for build wave 1.

The pipeline itself can't say which connection a job uses: its `azureSubscription:` values sit in `task:` inputs, and every task is rejected before anything runs.

## Decision

Proposed:

1. **A local stand-in for service connections, not a task.** Connections are Azure service principals, defined on the host, outside the repository, one file per connection, for example `~/.ci-sandbox/connections/<name>.env`, holding the tenant ID, client ID, a client secret or a certificate path, and the subscription ID. The format is for Azure only; it has no type field.
2. **The only credential source is that service principal file.** The user's own `az login` and token cache are never read, mounted or reused.
3. **A mapping file names a connection per job.** `run-sandbox --connections <file>` passes a host-side mapping file of job ids to connection names. Job ids are the planned ids `<stage>.<job>`, as `--plan` prints them; a key naming a matrix or `parallel` job applies to every copy, and a key naming one copy applies to it alone and wins. The mapping file is the only link between a job and a connection, because the pipeline's `azureSubscription:` values can't be matched (see Context).
4. **A job with no mapping gets no connection:** it doesn't sign in, and its steps see no Azure variables. A mapping that names an unknown job, or a connection with no file, fails validation before anything runs, as does a connection file that is invalid.
5. **Each mapped job signs in before its first step,** in its own fresh container ([0038](0038-fresh-container-per-job.md)), as the step user: `az login --service-principal`, then `az account set --subscription`. As `AzureCLI@2` does with `addSpnToEnvironment`, steps get `servicePrincipalId`, `servicePrincipalKey`, `tenantId` and the subscription as environment variables.
6. **Credentials reach the container only at run time,** through the job's environment variables or an in-memory file. They are never in the image, the workspace, the run folder or the repository, and their values are masked in logs.
7. **The sign-in hosts are never added automatically.** If `login.microsoftonline.com` or `management.azure.com` isn't on the allowlist, the run fails before any job starts, with a message saying which to add ([0043](0043-single-allowlist-file.md)).

Hard requirement 6 is unchanged: no task, including `AzureCLI@2`, runs or is emulated. The design is the `service-connections` spec in `docs/specs/`, with the mapping file's format and matching rules in `docs/specs/interfaces.md` §13.2.

### The owner's answers (2026-12-12)

The repository owner answered three of the spec's open questions on 2026-12-12; points 1 to 4 above record them. The record stays Proposed until the owner accepts it.

1. **Credential source:** a service principal file on the host only; no reuse of the owner's own `az login` (point 2).
2. **Connections per run or per job:** a mapping file per job, chosen over the recommended single `--connection <name>` per run (points 3 and 4).
3. **Connection types:** Azure only; no `type` field, and no format for other connection types (point 1).

On 2026-12-13 the owner answered the last one:

4. **Skipping the real sign-in test:** accepted. The optional real sign-in test may be skipped with a `require_connection` helper, used only when `CI_SANDBOX_TEST_CONNECTION` is unset. A skipped test is unverified, as with `require_docker`.

## Consequences

- Pipelines that use `az` after a service-connection sign-in can be checked locally, with the user's own service principals, and different jobs can use different subscriptions, as in ADO.
- The user keeps the mapping file in step with the pipeline's job names, including matrix entries; `--plan` shows the planned ids and each job's connection, and a stale key fails validation rather than being ignored.
- Real credentials are handled on the developer's machine. Masking, the in-memory certificate file and the rule against command-line secrets are what keep them out of logs and the run folder; a step can still print or exfiltrate a secret it was given, as in ADO, but only to an allowlisted host. A job with no mapping never receives any credential.
- The allowlist has to include the Azure sign-in hosts for any run that maps a connection, which widens what every job in that run can reach, mapped or not.

## Alternatives considered

- **Emulate `AzureCLI@2`.** Not chosen: tasks are out of scope for good ([0012](0012-bash-only-steps.md)).
- **Match the pipeline's `azureSubscription:` values.** Not possible: they are task inputs, and tasks are rejected before anything runs.
- **One connection per run, chosen with `--connection <name>`.** Not chosen by the owner: every job would sign in as the same principal, where real pipelines often use different connections per job or stage.
- **Put credentials in the repository or the image.** Not chosen: `AGENTS.md` forbids secrets there.
- **Mount the user's own `az` token cache.** Not chosen by the owner: it acts as the user, not as the pipeline's service principal.
- **A `type` field for other connection types later.** Not chosen by the owner: Azure only.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-12-12: Proposed
- 2026-12-13: Accepted (by the repository owner, with the wave 0 and wave 1 specs)
