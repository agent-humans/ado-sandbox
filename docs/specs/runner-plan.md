# Runner plan

Status: Draft   Wave: 1   Depends on: shared-files, interfaces §4, interfaces §5, interfaces §13

## Goal

Build the runner's front half: `bin/run-pipeline.py`, on the host ([0039](../decisions/0039-host-side-orchestrator.md)), loads the input for all three modes, validates it, rejects every non-bash step and unexpanded template before anything runs, and prints the plan. With `--plan` it prints the plan JSON of interfaces §5 and stops, with no Docker. Planning includes stage and job order from `dependsOn`, and the expansion of `strategy: matrix`, `parallel` and `deployment` `runOnce` jobs, because those decide what the plan shows.

## Scope

In:

- The CLI in interfaces §5, mode handling (`steps` and `script` become one stage and one job), YAML loading, validation with every error collected, planning and ordering, the JSON and text plan.
- The `--connections` mapping file (interfaces §13.2, [0056](../decisions/0056-local-service-connections-for-az.md), Proposed): parsing it, matching its keys to the planned job ids after matrix and parallel expansion, setting each job's `connection`, and reporting `connections-file`, `unknown-job` and `unknown-connection`. It only checks that `<name>.env` exists in the connections folder; it never reads a connection file, so no credential passes through the plan. Validating the connection files is service-connections' `bin/connections.py`, which pipeline-mode runs.
- Dispatch after a valid plan, without `--plan`: call `orchestrator.pipeline.run(plan, options)` (pipeline-mode). If that module isn't installed yet, exit 4 with `run-pipeline: execution isn't built yet`.

Out: running steps, variables, conditions and logging commands (runner-exec); running jobs in order, job conditions, output variables, the summary (pipeline-mode); the end-to-end fixtures (fixtures).

## Owns

- `bin/run-pipeline.py`
- `bin/orchestrator/__init__.py`
- `bin/orchestrator/load.py`
- `bin/orchestrator/validate.py`
- `bin/orchestrator/plan.py`
- `tests/runner-plan-test.bats`
- `tests/fixtures/runner-plan/**`

## Interface

- CLI, plan JSON schema, error codes and text plan: interfaces §5.1 to §5.3. Exit codes: interfaces §4 (0, 2, 3, 4).
- Python 3.12+, standard library and `pyyaml` only (`AGENTS.md` Conventions). No network, no package installs.
- The host-side modules are the package `bin/orchestrator/`, not `runner`, so they don't clash with the job runner's package `sandbox/runner/`. `bin/run-pipeline.py` puts the checkout's `bin/` and `sandbox/` folders on `sys.path`, so host code can also import `runner.conditions` and `runner.expand` (runner-exec).
- Tests call `python3 bin/run-pipeline.py <mode> --plan <fixture>` on the host ([0050](../decisions/0050-tests-run-on-host.md)); the host has Python 3.12+ and `pyyaml` and inspect the JSON with `python3 -c` or `jq`.

## Acceptance

1. A `steps` file with two `bash:` steps plans one stage `__default`, one job `__default.Job` and two steps, `valid: true`, exit 0.
2. A document with a top-level `steps:` key is accepted in `steps` mode.
3. `script` mode plans one job with one `bash` step whose `filePath` is the script and whose `arguments` are the extra arguments.
4. A `script:` step is planned as `"kind": "bash"`.
5. HR6: a `task:` step (`Bash@3`, `CmdLine@2` and any other) gives a `non-bash-step` error naming the stage, job, step index and display name, exit 3.
6. HR6: `publish:`, `download:`, `getPackage:`, `pwsh:`, `powershell:` and step-level `template:` each give a `non-bash-step` error.
7. HR6: a pipeline with three rejected steps in different jobs lists all three errors.
8. `template:`, `extends:` or `${{` anywhere gives `not-fully-built`, and the message says how to download the full YAML.
9. An unknown key gives `unsupported-key` naming the key and its path.
10. `checkout: self` and `checkout: none` are planned as `checkout` steps; `checkout: other` gives `unsupported-checkout`.
11. Nothing is ignored silently ([0059](../decisions/0059-ado-placement-keys-accepted-with-warning.md)). The pipeline-level keys `trigger`, `pr`, `schedules`, `pool`, `resources.pipelines` and `lockBehavior`, and the job-level keys `pool`, `workspace`, `uses`, `templateContext` and `cancelTimeoutInMinutes` (on `job:` and `deployment:` jobs), are accepted: each occurrence adds one `ado-only-key` entry to `warnings` (interfaces §5.1) naming the key and its path, and none is an error. Any other unsupported key, at any level (for example `pool` on a stage, or `resources.repositories`), still gives `unsupported-key` and exit 3.
12. A job with `container:` or `services:` gives `container-job` or `services`, and a pipeline-level `resources.containers` entry that a job uses gives `container-job` naming `resources.containers` ([0049](../decisions/0049-reject-container-jobs-and-services.md)).
13. A variable `group:` with no `--var` or `--var-file` value gives `variable-group`; with the values given, it is valid.
14. Stages are ordered by `dependsOn`, ties in document order; jobs within a stage likewise.
15. A `dependsOn` naming a missing stage or job gives `unknown-dependency`; a cycle gives `dependency-cycle`; a repeated name gives `duplicate-name`.
16. A matrix with entries `linux` and `mac` becomes jobs `<stage>.<job>_linux` and `<stage>.<job>_mac`, each with its entry's variables; a job depending on the original name depends on both.
17. `parallel: 3` becomes three jobs with `parallelIndex` 1, 2, 3.
18. A `deployment:` job with `runOnce` is planned as `kind: deployment` with its hook steps flattened in the interfaces §5.1 order; other strategies give `unsupported-key`.
19. Omitted step and job properties get the defaults in interfaces §5.1.
20. With `--plan` the runner prints only JSON on stdout, and it parses.
21. Without `--plan`, a valid input prints the text plan of interfaces §5.3 before dispatching.
22. A missing input file, an unknown mode or a bad `--var` (no `=`) exits 2 with `run-pipeline:` on stderr and no JSON.
23. The runner never opens a network connection or runs a subprocess during `--plan` (checked by running it with no network and a `PATH` holding no tools other than `python3`).
24. Without `--connections`, every job's `connection` is `null`; with a mapping file `Build.Compile=dev`, `Build.Compile`'s `connection` is `dev` and every other job's is `null`.
25. A mapping key `<stage>.<job>` for a matrix or `parallel` job sets `connection` on every copy; a key naming one copy (`Build.Test_mac`) sets that copy only and wins over the original-name key, whichever comes first in the file.
26. In `steps` and `script` modes the key `__default.Job` maps the one job.
27. A key that matches no planned job gives `unknown-job` naming the key and listing the planned job ids; keys differing only in case don't match (`build.compile` for `Build.Compile`).
28. A value with no `<name>.env` in `$CI_SANDBOX_CONNECTIONS_DIR` gives `unknown-connection` naming the job and the connection, and listing the connections there.
29. A line with no `=`, an empty key or value, a value that isn't a valid connection name (interfaces §13.1), or a key given twice gives `connections-file` naming the line number.
30. Mapping errors are collected with every other validation error, `valid` is false and the exit code is 3; a missing or unreadable mapping file exits 2 with `run-pipeline:` on stderr.
31. The plan JSON, the text plan and stderr never contain anything read from a connection file; `--plan` with `--connections` opens no connection file (checked with connection files that aren't readable).
32. Each pipeline-level ADO-only key gives exactly one warning, and a job-level `pool` on two jobs gives two, each with its own path (`stages[0].jobs[0].pool`, `stages[0].jobs[1].pool`); warnings keep document order.
33. Without `--plan`, the text plan prints one `[warning]` line per warning, naming the key and its path, before the first stage (interfaces §5.3), so it is in the run log (`output.log`); with `--plan`, stdout holds only the JSON, and each warning is also printed on stderr as `run-pipeline: warning: <message>`.
34. Warnings never change `valid` or the exit code: a pipeline whose only findings are warnings plans with `valid: true` and exit 0, and a pipeline with a warning and an error reports both, exit 3.

## Stress cases

1. Invalid YAML gives `yaml-error` with the line number, exit 3.
2. An empty file, or one with no steps, gives `empty`.
3. `${{` inside a quoted string or a step body still gives `not-fully-built`.
4. A step whose only key is unknown (`foo: bar`) is a `non-bash-step` error that names `foo`.
5. A pipeline of 200 jobs plans in under 2 seconds.
6. YAML anchors and aliases are resolved; tags that construct Python objects are refused (`yaml.safe_load`).
7. Unicode display names and stage names survive into the JSON unchanged.
8. A file with CRLF line endings plans the same as with LF.
9. Duplicate keys in a mapping are an error, not a silent last-wins.
10. `dependsOn: []` on a stage means no dependencies, unlike an omitted `dependsOn`, which means the previous stage (ADO semantics).
11. A mapping file with CRLF line endings, comments and blank lines, and a connection name with spaces, matches the same as with LF.
12. A mapping file for a pipeline that fails validation for another reason (a `task:` step) reports both the step error and any mapping error together.
13. A real-shaped pipeline with `trigger`, `pr`, `pool` at pipeline level and on every job, and `workspace: { clean: all }` on a job plans valid, with one warning per occurrence and no `unsupported-key`; the same keys nested where they don't belong (`pool` inside `steps`, `trigger` inside a job) are errors.

## Decisions

- [0011](../decisions/0011-fully-built-yaml-primary-input.md)
- [0012](../decisions/0012-bash-only-steps.md)
- [0039](../decisions/0039-host-side-orchestrator.md)
- [0045](../decisions/0045-ado-only-until-second-format.md)
- [0048](../decisions/0048-document-full-yaml-download.md)
- [0049](../decisions/0049-reject-container-jobs-and-services.md)
- [0050](../decisions/0050-tests-run-on-host.md)
- [0057](../decisions/0057-bash-steps-call-script-files.md) (this spec's own fixtures under `tests/fixtures/runner-plan/` follow it)
- [0059](../decisions/0059-ado-placement-keys-accepted-with-warning.md)

## Open

None.
