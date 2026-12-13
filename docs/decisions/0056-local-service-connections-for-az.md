# 0056. Local service connections for az

- **Date:** 2026-12-12
- **Area:** pipeline
- **Deciders:** Repository owner
- **Supersedes:** none

## Context

Real pipelines often call `az` after an `AzureCLI@2` task has signed in with an ADO service connection. ci-sandbox runs bash steps only, and every `task:` is rejected ([0012](0012-bash-only-steps.md), hard requirement 6), so those pipelines are rewritten as `bash:` steps that call `az` directly. Without a sign-in, those steps fail locally where they pass in ADO. The owner made this a priority for build wave 1.

## Decision

Proposed:

1. **A local stand-in for service connections, not a task.** Connections are defined on the host, outside the repository, one file per connection named like the pipeline's `azureSubscription` value, for example `~/.ci-sandbox/connections/<name>.env`, holding the tenant ID, client ID, a client secret or a certificate path, and the subscription ID. A `type` field lets the format hold other connection types later; only Azure is built.
2. **The run selects one connection** with `run-sandbox --connection <name>`.
3. **Each job signs in before its first step,** as the step user: `az login --service-principal`, then `az account set --subscription`. As `AzureCLI@2` does with `addSpnToEnvironment`, steps get `servicePrincipalId`, `servicePrincipalKey`, `tenantId` and the subscription as environment variables.
4. **Credentials reach the container only at run time,** through environment variables or an in-memory file. They are never in the image, the workspace, the run folder or the repository, and their values are masked in logs.
5. **The sign-in hosts are never added automatically.** If `login.microsoftonline.com` or `management.azure.com` isn't on the allowlist, the run fails before anything starts, with a message saying which to add ([0043](0043-single-allowlist-file.md)).

Hard requirement 6 is unchanged: no task, including `AzureCLI@2`, runs or is emulated. The design is the `service-connections` spec in `docs/specs/`.

## Consequences

- Pipelines that use `az` after a service-connection sign-in can be checked locally, with the user's own service principal.
- Real credentials are handled on the developer's machine. Masking, the in-memory certificate file and the rule against command-line secrets are what keep them out of logs and the run folder; a step can still print or exfiltrate a secret it was given, as in ADO, but only to an allowlisted host.
- The allowlist has to include the Azure sign-in hosts for any run that uses a connection, which widens what steps can reach in those runs.
- Open: the credential source, one connection per run or per job, and whether the format allows other types (the spec's Open list).

## Alternatives considered

- **Emulate `AzureCLI@2`.** Not chosen: tasks are out of scope for good ([0012](0012-bash-only-steps.md)).
- **Put credentials in the repository or the image.** Not chosen: `AGENTS.md` forbids secrets there.
- **Mount the user's own `az` token cache.** Left open (spec Open 1): simpler, but it acts as the user, not as the pipeline's service principal.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-12-12: Proposed
