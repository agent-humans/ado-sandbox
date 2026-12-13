# 0062. Exclude example and fixture pipelines from Biome

- **Date:** 2026-12-13
- **Area:** dev-experience
- **Deciders:** Repository owner
- **Supersedes:** none

## Context

Biome checks and formats YAML ([0030](0030-lint-and-format-with-biome.md)). Real pipelines are downloaded from ADO and should stay exactly as ADO produced them, so their expected results still match. progress.md "Awaiting" item 9 and the fixtures spec asked whether `examples/pipelines/` and `tests/fixtures/` should be excluded. The owner answered on 2026-12-13.

## Decision

`biome.json` excludes `examples/pipelines/` and `tests/fixtures/`. Biome checks every other file type it supports, as before. The fixtures spec owns `biome.json` for this change.

## Consequences

- Fixture pipelines stay byte for byte as ADO produced them.
- Formatting in those folders is no longer checked; their format test (`tests/fixtures-test.bats`) and `scripts/check-conventions.sh` still check what matters there.

## Alternatives considered

- **Reformat fixtures to Biome's style.** Not chosen by the owner: the fixtures would no longer be what ADO produced.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-12-13: Accepted
