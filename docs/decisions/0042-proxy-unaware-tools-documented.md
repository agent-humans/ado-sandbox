# 0042. Document proxy settings for proxy-unaware tools; preconfigure only on demand

- **Date:** 2026-11-28
- **Area:** toolchain
- **Deciders:** Repository owner
- **Supersedes:** none

## Context

Some tools ignore `HTTP_PROXY` and `HTTPS_PROXY`: Java and Maven need `-Dhttps.proxyHost`, Gradle reads `gradle.properties`, and some Go and .NET tools behave differently. Open question 3 in `docs/architecture.md` asked whether the image should preconfigure the common ones.

## Decision

- The customize-toolchain skill documents how to point each common proxy-unaware tool at the proxy (Java and Maven, Gradle, and notes for npm, pip, Go and .NET).
- The image preconfigures a tool only when a real pipeline needs it, and then only with a test that the tool reaches an allowlisted host through the proxy and is blocked otherwise.
- The proxy settings the image already sets (the environment variables, apt and git, per [architecture §4.1](../architecture.md#41-sandbox-image-dockerfile)) stay.

## Consequences

- The image stays small and holds no configuration for tools it may not even have.
- A pipeline using Maven or Gradle must configure the proxy itself, or the user adds it to the Dockerfile's custom section, until a preconfigured version is justified.

## Alternatives considered

- **Preconfigure npm, pip, Maven, Gradle and dotnet now.** More convenient, but adds untested-by-real-use configuration.
- **Docs only, never preconfigure.** Rejected: once a real pipeline needs a tool configured, the image should do it.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-11-28: Accepted
