# 0048. Document how to get the full YAML; no fetch helper

- **Date:** 2026-11-28
- **Area:** dev-experience
- **Deciders:** Repository owner
- **Supersedes:** none

## Context

The primary input is fully built ADO YAML ([0011](0011-fully-built-yaml-primary-input.md)). Open question 9 in `docs/architecture.md` asked whether to provide a host-side helper that fetches it from the ADO preview API with a personal access token (PAT).

## Decision

ci-sandbox provides no fetch helper. The docs explain the two manual ways: "Download full YAML" in the ADO pipeline editor, and a preview run through the REST API, which returns `finalYaml`. No code in this repository handles a PAT or contacts Azure DevOps.

## Consequences

- No credentials pass through ci-sandbox, and its scope stays "does not connect to Azure DevOps".
- Users download the YAML themselves before each run where it changed.

## Alternatives considered

- **A `fetch-full-yaml` helper on the host.** Convenient, but it handles a PAT and contacts ADO, outside the sandbox and its allowlist.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-11-28: Accepted
