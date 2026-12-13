# Fixtures

Status: Draft   Wave: 1   Depends on: shared-files, interfaces §12

## Goal

Collect the acceptance inputs for the primary goal and record what each must produce: real fully built pipelines in `examples/pipelines/` with secrets removed, the small examples, and synthetic pipelines for the cases verify-change names, each with an expected-result file in interfaces §12 format. A format test keeps them consistent. This is architecture §11 step 1; pipeline-mode runs them end to end.

## Scope

In:

- `examples/hello.sh`, `examples/steps.yml`.
- Real pipelines from the owner, with `task:` steps rewritten as `bash:` steps.
- Synthetic pipelines: a passing multi-stage pipeline, a deliberately failing step, a `task:` step that must be rejected, an unexpanded template, a `continueOnError` step (`SucceededWithIssues`), an output variable passed between jobs and stages, a matrix, and a step that reaches a host not on the allowlist.
- `tests/fixtures-test.bats`, which checks the fixtures' format, not their behavior.

Out: running them (pipeline-mode); runner unit fixtures (`tests/fixtures/runner-plan/`, `tests/fixtures/runner-exec/`).

## Owns

- `examples/**`
- `tests/fixtures/pipelines/**`
- `tests/fixtures-test.bats`

## Interface

- File pairs and the expected-result schema: interfaces §12.
- Synthetic pipelines are named `synthetic-<case>.full.yml`; real ones keep a short name chosen by the owner.

## Acceptance

1. Every `examples/pipelines/*.full.yml` has a matching `tests/fixtures/pipelines/<name>.expected.json`, and every expected file names an existing input.
2. Every expected file is valid JSON with the keys in interfaces §12, and `exitCode` is one of the codes in interfaces §4.
3. An expected file with `exitCode` 3 has an empty `jobs` list and at least one `errorCodes` entry; any other has an empty `errorCodes`.
4. No example contains `template:`, `extends:` or `${{`, except `synthetic-unexpanded.full.yml`, whose expected `errorCodes` is `["not-fully-built"]`.
5. No example contains a `task:` step, except `synthetic-task.full.yml`, whose expected `errorCodes` is `["non-bash-step"]`.
6. No fixture or example matches the secret patterns: `AKIA[0-9A-Z]{16}`, `-----BEGIN .*PRIVATE KEY-----`, a 52-character ADO PAT shape after `PAT` or `token`, `password:` with a non-empty value (`AGENTS.md` "No secrets").
7. Each synthetic case listed in Scope exists.
8. `examples/hello.sh` passes `scripts/check-shell.sh`.
9. `examples/steps.yml` is a bare list of `bash:` and `script:` steps.
10. At least two real pipelines from the owner are present (blocked until Open 1 is answered).

## Stress cases

1. An expected file whose `input` path uses backslashes fails the format test.
2. An example with CRLF line endings fails the format test (fixtures stay LF).
3. An expected `jobs` entry whose `id` doesn't follow interfaces §5.1 naming fails.
4. An expected `blocked` host that is on the committed allowlist fails (the case would pass for the wrong reason).
5. An orphan expected file with no input fails.

## Decisions

- [0011](../decisions/0011-fully-built-yaml-primary-input.md)
- [0012](../decisions/0012-bash-only-steps.md)
- [0016](../decisions/0016-test-first.md)
- [0048](../decisions/0048-document-full-yaml-download.md)

## Open

1. **Real pipelines.** progress.md "Awaiting" item 6: which two or three real fully built pipelines, with secrets removed? Acceptance 10 is blocked until then.
2. **Biome and YAML fixtures.** progress.md "Awaiting" item 9: should `examples/pipelines/` and `tests/fixtures/` be excluded from Biome, so fixtures stay exactly as ADO produced them?
3. **Source of the expected results.** Recorded from a real ADO run of each pipeline, or written by hand from reading it?
