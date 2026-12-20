# env.sh keeps the two variables login.sh needs

- **Date:** 2026-12-20
- **Area:** pipeline
- **Deciders:** Repository owner
- **Supersedes:** none
- **Summary:** Variables env.sh keeps for login.sh: `CI_SANDBOX_CONN_NAME` and `CI_SANDBOX_CONN_CERT_PEM`, masked by the job runner

## Context

[0056](0056-local-service-connections-for-az.md) signs each mapped job in to `az` before its first step. The service-connections spec's Acceptance 8 said that sourcing `sandbox/connections/env.sh` unsets every `CI_SANDBOX_CONN_*` variable. `docs/specs/interfaces.md` §13.4 said it unsets every one except those `login.sh` needs, which it passes on. Both can't hold: `login.sh` runs as a separate process, as `vsts`, after the entry point sources `env.sh`, and it needs the connection name (for `connections: sign-in failed for <name>`) and, for a certificate, the PEM content, which it writes to a file under `/dev/shm`. The client ID, tenant, subscription and client secret reach it through the step variables `env.sh` exports. The conflict was found while building the spec.

## Decision

1. Sourcing `env.sh` exports the step variables of interfaces §13.4 and unsets every `CI_SANDBOX_CONN_*` variable except `CI_SANDBOX_CONN_NAME` and `CI_SANDBOX_CONN_CERT_PEM`, which `login.sh` uses.
2. The job runner masks `CI_SANDBOX_CONN_CERT_PEM`'s value, and each line of its PEM body, as interfaces §13.5 already lists.
3. The service-connections spec's Acceptance 8 reads: with the hand-off variables set, `env.sh` exports `servicePrincipalId`, `servicePrincipalKey` (or `servicePrincipalCertificatePath`), `tenantId` and `subscriptionId`, and unsets every `CI_SANDBOX_CONN_*` variable except `CI_SANDBOX_CONN_NAME` and `CI_SANDBOX_CONN_CERT_PEM`.

## Consequences

- No other spec changes: the entry point (sandbox-image) sources `env.sh` and runs `login.sh`, as its spec says.
- The certificate's PEM content stays in the entry point's environment, so the job runner and the steps can see it; masking keeps it out of step output. A step can still read it, as it can read `servicePrincipalKey`.

## Alternatives considered

- **Unset every `CI_SANDBOX_CONN_*` variable, and pass the two under a private prefix.** Not chosen: the entry point would have to unset them after `login.sh`, which changes sandbox-image's spec.
- **`env.sh` writes the certificate file itself.** Not chosen: `env.sh` is sourced as root, so the file's owner and mode would depend on the caller, and the connection name still needs a variable.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-12-20: Accepted
