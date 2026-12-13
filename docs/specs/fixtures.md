# Fixtures

Status: Ready   Wave: 1   Depends on: shared-files, interfaces §12, interfaces §13

## Goal

Collect the acceptance inputs for the primary goal and record what each must produce: the small examples, synthetic pipelines for the cases verify-change names, a synthetic pipeline that signs in to Azure with bash only, and real fully built pipelines from the owner as they arrive, each with an expected-result file in interfaces §12 format. A format test keeps them consistent, and `scripts/check-conventions.sh` checks that every step in them calls a script file rather than holding inline bash ([0057](../decisions/0057-bash-steps-call-script-files.md)). This is architecture §11 step 1; pipeline-mode runs them end to end.

## Scope

In:

- `examples/hello.sh`, `examples/steps.yml`.
- Synthetic pipelines: a passing multi-stage pipeline, a deliberately failing step, a `task:` step that must be rejected, an unexpanded template, a `continueOnError` step (`SucceededWithIssues`), an output variable passed between jobs and stages, a matrix, a step that reaches a host not on the allowlist, and `synthetic-azure-bash` (below). The scripts their steps call, under `examples/pipelines/scripts/`.
- `synthetic-azure-bash.full.yml` ([0061](../decisions/0061-acceptance-pipelines-and-expected-results.md)): signs in to Azure and lists resource groups, with bash only and no task. It counts as one of the pipelines acceptance 10 asks for.
- Real pipelines from the owner, with `task:` steps rewritten as one-line `bash:` steps that call a script, added as the owner supplies them; they don't block this spec.
- Expected results: recorded from a real ADO run for each real pipeline; written by hand for synthetic ones that can't run in ADO the same way (`synthetic-task`, `synthetic-unexpanded`, `synthetic-blocked` and similar) ([0061](../decisions/0061-acceptance-pipelines-and-expected-results.md)).
- `tests/fixtures-test.bats`, which checks the fixtures' format, not their behavior.
- The no-inline-bash check (interfaces §12, [0057](../decisions/0057-bash-steps-call-script-files.md)): a new numbered rule in `scripts/check-conventions.sh`, which already runs as a Stop hook and in CI, with its tests in `tests/check-conventions-test.bats`. It covers every pipeline and step list under `examples/` and `tests/fixtures/`, including other specs' runner fixtures.
- `biome.json`: excluding `examples/pipelines/` and `tests/fixtures/` from Biome ([0062](../decisions/0062-exclude-fixture-yaml-from-biome.md)). This spec is the only one that changes `biome.json`.

Out: running them (pipeline-mode); runner unit fixtures (`tests/fixtures/runner-plan/`, `tests/fixtures/runner-exec/`), which their own specs write and this spec's check covers; the `require_connection` helper (service-connections); adding the Azure sign-in hosts to the allowlist (the owner's decision, never a test's).

## Owns

- `examples/**`
- `tests/fixtures/pipelines/**`
- `tests/fixtures-test.bats`
- `scripts/check-conventions.sh`
- `tests/check-conventions-test.bats`
- `biome.json`

## Interface

- File pairs, the expected-result schema (including the optional `requires`), the source of expected results and the no-inline-bash rule: interfaces §12.
- Synthetic pipelines are named `synthetic-<case>.full.yml`; real ones keep a short name chosen by the owner.
- Scripts that example and fixture steps call live next to them: `examples/pipelines/scripts/` for the pipelines, `examples/` for `examples/steps.yml`. A step calls them by their path from the repository root, for example `bash: ./examples/pipelines/scripts/azure-signin.sh`.
- `synthetic-azure-bash.full.yml`:
  - two jobs, `Dev` then `Prod` (`Prod` has `dependsOn: Dev`), with no stages, so their ids are `__default.Dev` and `__default.Prod`;
  - `Dev` uses the variable group `azure-sp-dev` and `Prod` uses `azure-sp-prod`. The groups' variables are `DEV_AZURE_TENANT_ID`, `DEV_AZURE_CLIENT_ID`, `DEV_AZURE_CLIENT_SECRET` and `DEV_AZURE_SUBSCRIPTION_ID`, and the same with `PROD_`, so one flat `--var-file` holds both without collisions;
  - each job has `checkout: self`, then two steps, each one line: `bash: ./examples/pipelines/scripts/azure-signin.sh` and `bash: ./examples/pipelines/scripts/azure-list-groups.sh`. Each step maps its job's four variables to `AZURE_TENANT_ID`, `AZURE_CLIENT_ID`, `AZURE_CLIENT_SECRET` and `AZURE_SUBSCRIPTION_ID` through `env:`; the secret reaches the step only that way, as in ADO;
  - `azure-signin.sh` checks that the four `AZURE_*` variables are set and non-empty, naming each missing one and exiting 1 before calling `az`; then signs in with `az login --service-principal`, runs `az account set --subscription "$AZURE_SUBSCRIPTION_ID"` and `az account show`. It never prints the secret, and never passes it in a way that echoes it. `azure-list-groups.sh` runs `az group list`;
  - its expected file is written by hand: `"requires": ["connection"]`, exit code 0, `Succeeded`, both jobs `Succeeded`, and `args` naming no values. Running it needs the Azure sign-in hosts on the allowlist, an image built with `INSTALL_AZCLI=true` (toolchain-args) and real values, which pipeline-mode's test supplies behind `require_connection`.
- The check in `scripts/check-conventions.sh` reads every `*.yml` and `*.yaml` under `examples/` and `tests/fixtures/` that holds steps (a top-level list, or `steps:` at any level), with `yaml.safe_load` through `python3`, as its Python rule does. For each `bash:` or `script:` step it fails, naming the file, the step's position and display name, and the reason, when the body isn't one line, when its first word isn't a path to a file that exists in the repository (relative to the root, or after `$(Build.SourcesDirectory)/` or `$(System.DefaultWorkingDirectory)/`), or when it holds any of the characters or forms interfaces §12 forbids. A file with a `# conventions: inline-bash (<reason>)` line is skipped. A file that isn't valid YAML is skipped, because a fixture may be invalid on purpose. Without `python3` it notes that the rule is NOT VERIFIED, as the Python rule does.

## Acceptance

1. Every `examples/pipelines/*.full.yml` has a matching `tests/fixtures/pipelines/<name>.expected.json`, and every expected file names an existing input.
2. Every expected file is valid JSON with the keys in interfaces §12, `requires` being optional and, when present, `["connection"]`, and `exitCode` is one of the codes in interfaces §4.
3. An expected file with `exitCode` 3 has an empty `jobs` list and at least one `errorCodes` entry; any other has an empty `errorCodes`.
4. No example contains `template:`, `extends:` or `${{`, except `synthetic-unexpanded.full.yml`, whose expected `errorCodes` is `["not-fully-built"]`.
5. No example contains a `task:` step, except `synthetic-task.full.yml`, whose expected `errorCodes` is `["non-bash-step"]`.
6. No fixture or example matches the secret patterns: `AKIA[0-9A-Z]{16}`, `-----BEGIN .*PRIVATE KEY-----`, a 52-character ADO PAT shape after `PAT` or `token`, `password:` with a non-empty value (`AGENTS.md` "No secrets").
7. Each synthetic case listed in Scope exists.
8. `examples/hello.sh` and every script under `examples/pipelines/scripts/` pass `scripts/check-shell.sh` and `scripts/check-conventions.sh` (shebang, `set -euo pipefail`, executable).
9. `examples/steps.yml` is a bare list of `bash:` and `script:` steps, each a one-line call to a script file in the repository (for example `bash: ./examples/hello.sh`), with no inline logic, and it passes the no-inline-bash check.
10. `examples/pipelines/` holds `synthetic-azure-bash.full.yml`, which counts as one of the acceptance pipelines. Real pipelines from the owner are added as the owner supplies them, each with an expected file recorded from a real ADO run; their absence doesn't fail this spec ([0061](../decisions/0061-acceptance-pipelines-and-expected-results.md)).
11. `synthetic-azure-bash.full.yml` has exactly the jobs `Dev` and `Prod`, `Prod` depending on `Dev`; `Dev` names only the group `azure-sp-dev` and `DEV_` variables, `Prod` only `azure-sp-prod` and `PROD_` variables; each job's first step is `checkout: self`; every other step is one line calling `azure-signin.sh` or `azure-list-groups.sh`, and maps the four `AZURE_*` variables through `env:`.
12. `azure-signin.sh`, run on the host with any of the four `AZURE_*` variables unset or empty and a fake `az` on `PATH`, exits 1 naming each missing variable and calls no `az`; with all four set it calls `az login --service-principal`, `az account set --subscription <id>` and `az account show`, and the secret appears in none of its output.
13. `scripts/check-conventions.sh` fails, naming the file, the step and the reason, for each of: a multi-line `bash:` body, a `script:` body with `;`, `&&`, `||`, `|`, `>`, a backquote or `$(date)`, a body calling a script that doesn't exist, and a body whose first word is a command rather than a script path (`echo hi`). It passes for `bash: ./examples/hello.sh`, `bash: ./examples/hello.sh $(Configuration) --flag`, and `script: $(Build.SourcesDirectory)/examples/hello.sh`.
14. The check covers `tests/fixtures/` as well as `examples/`, though the other conventions rules skip `tests/fixtures/`: an inline body in `tests/fixtures/runner-exec/x.yml` fails.
15. A file with `# conventions: inline-bash (<reason>)` passes with inline bodies; the line with an empty reason fails. Within `examples/pipelines/`, only `synthetic-task.full.yml` and `synthetic-unexpanded.full.yml` carry it.
16. Every pipeline and step list in the repository passes the check when this spec merges, with no exemption beyond acceptance 15.
17. `biome.json` excludes `examples/pipelines/` and `tests/fixtures/`, and `scripts/check-lint.sh` still checks every other file it did: an unformatted YAML file under `examples/pipelines/` passes `pnpm lint`, and the same file at the repository root fails it.

## Stress cases

1. An expected file whose `input` path uses backslashes fails the format test.
2. An example with CRLF line endings fails the format test (fixtures stay LF).
3. An expected `jobs` entry whose `id` doesn't follow interfaces §5.1 naming fails.
4. An expected `blocked` host that is on the committed allowlist fails (the case would pass for the wrong reason).
5. An orphan expected file with no input fails.
6. The no-inline-bash check judges the body YAML produces, not the source line: a `|` block holding one call and a trailing newline passes (surrounding whitespace is trimmed); a `|` block holding two lines fails; a script path that leaves the repository with `..`, or names a folder, fails.
7. A fixture that is invalid YAML on purpose (a runner-plan `yaml-error` fixture) doesn't crash the check, and the other rules still run.

## Decisions

- [0011](../decisions/0011-fully-built-yaml-primary-input.md)
- [0012](../decisions/0012-bash-only-steps.md)
- [0016](../decisions/0016-test-first.md)
- [0030](../decisions/0030-lint-and-format-with-biome.md)
- [0036](../decisions/0036-enforce-rules-as-code-prune-text-by-eval.md)
- [0048](../decisions/0048-document-full-yaml-download.md)
- [0057](../decisions/0057-bash-steps-call-script-files.md)
- [0061](../decisions/0061-acceptance-pipelines-and-expected-results.md)
- [0062](../decisions/0062-exclude-fixture-yaml-from-biome.md)

## Open

None.
