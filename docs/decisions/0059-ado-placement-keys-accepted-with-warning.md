# 0059. Keys that only place a run in ADO are accepted with a warning; nothing is ignored silently

- **Date:** 2026-12-13
- **Area:** pipeline
- **Deciders:** Repository owner
- **Supersedes:** none

## Context

Fully built pipelines carry keys that only describe where and when ADO runs them: triggers, schedules, agent pools. Architecture §4.3 said they were "ignored, with an info line", and its feature table and runner rules disagreed on `lockBehavior`. The runner-plan spec asked which job-level keys are ignored rather than rejected. The owner answered on 2026-12-13.

## Decision

1. **Nothing is ignored silently.**
2. **Keys that only describe where and when ADO runs the pipeline are accepted, with one visible warning each,** in the plan output and the run log, naming the key and its location:
   - pipeline level: `trigger`, `pr`, `schedules`, `pool`, `resources.pipelines`, `lockBehavior`;
   - job level (including `deployment:` jobs): `pool`, `workspace`, `uses`, `templateContext`, `cancelTimeoutInMinutes`.
3. **Every other unsupported key is still rejected** before anything runs, with `unsupported-key` and exit 3.

## Consequences

- Real pipelines, which nearly always set a pool and a trigger, plan without edits, and the user still sees each key that has no local effect.
- A key that could change what runs stays an error, so a local pass still means something.
- The plan JSON's `ignored` list becomes `warnings`.

## Alternatives considered

- **Ignore the keys with one info line.** Not chosen by the owner: an info line is easy to miss, and "ignored" invited silent skipping.
- **Reject them.** Not chosen: almost every real pipeline would need editing before it could run.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-12-13: Accepted
