# Runner plan

Status: Draft   Wave: 1   Depends on: shared-files, interfaces §4, interfaces §5

## Goal

Build the runner's front half: `run-pipeline.py` loads the input for all three modes, validates it, rejects every non-bash step and unexpanded template before anything runs, and prints the plan. With `--plan` it prints the plan JSON of interfaces §5 and stops, with no Docker. Planning includes stage and job order from `dependsOn`, and the expansion of `strategy: matrix`, `parallel` and `deployment` `runOnce` jobs, because those decide what the plan shows.

## Scope

In:

- The CLI in interfaces §5, mode handling (`steps` and `script` become one stage and one job), YAML loading, validation with every error collected, planning and ordering, the JSON and text plan.
- Dispatch after a valid plan, without `--plan`: call `runner.pipeline.run(plan, options)` (pipeline-mode). If that module isn't installed yet, exit 4 with `run-pipeline: execution isn't built yet`.

Out: running steps, variables, conditions and logging commands (runner-exec); running jobs in order, job conditions, output variables, the summary (pipeline-mode); the end-to-end fixtures (fixtures).

## Owns

- `sandbox/run-pipeline.py`
- `sandbox/runner/__init__.py`
- `sandbox/runner/load.py`
- `sandbox/runner/validate.py`
- `sandbox/runner/plan.py`
- `tests/runner-plan-test.bats`
- `tests/fixtures/runner-plan/**`

## Interface

- CLI, plan JSON schema, error codes and text plan: interfaces §5.1 to §5.3. Exit codes: interfaces §4 (0, 2, 3, 4).
- Python 3.12+, standard library and `pyyaml` only (`AGENTS.md` Conventions). No network, no package installs.
- Tests call `python3 sandbox/run-pipeline.py <mode> --plan <fixture>` on the host and inspect the JSON with `python3 -c` or `jq`.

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
11. `pool`, `trigger`, `pr`, `schedules`, `resources.pipelines` and `lockBehavior` are listed in `ignored` and are not errors.
12. A job with `container:` or `services:` gives `container-job` or `services`.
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

## Decisions

- [0011](../decisions/0011-fully-built-yaml-primary-input.md)
- [0012](../decisions/0012-bash-only-steps.md)
- [0014](../decisions/0014-one-container-per-run.md) (Proposed)

## Open

1. **Where the runner lives.** RSR-0033 (pending merge) moves planning and orchestration to the host as `bin/run-pipeline.py`, with `sandbox/run-job.py` in each container. If it merges, this spec's Owns become `bin/run-pipeline.py` and `bin/runner/**`. Build against the in-container layout until then?
2. **Ignored versus rejected keys.** Architecture §4.3's feature table ignores `lockBehavior`, but its runner rules list doesn't. Which job-level keys are ignored rather than rejected: `pool`, `workspace`, `uses`, `templateContext`, `cancelTimeoutInMinutes`?
3. **`resources.containers`.** RSR-0043 (pending merge) also rejects pipeline-level `resources.containers` used by a job. Add it to acceptance 12?
4. **pyyaml on the host.** These tests run on the host. The macOS machine has no pyyaml (progress.md "Awaiting" item 7). Install it there, or run the `--plan` tests in the sandbox image?
