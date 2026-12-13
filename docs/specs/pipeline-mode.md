# Pipeline mode

Status: Draft   Wave: 3   Depends on: runner-exec, compose-network, host-wrapper, fixtures, service-connections, interfaces §4, interfaces §5, interfaces §6, interfaces §10, interfaces §12, interfaces §13

## Goal

Run a whole plan, on the host ([0039](../decisions/0039-host-side-orchestrator.md)): `orchestrator.pipeline.run` takes the plan from runner-plan and runs its jobs one at a time in plan order, evaluating stage and job conditions against earlier results, layering variables, passing output variables between jobs and stages, starting a fresh container per job, and printing the summary with the right exit code. Then prove the primary goal: every pipeline in `examples/pipelines/` runs end to end through `run-sandbox` and matches its expected result. This is architecture §11 step 7 and the "Done means" line.

## Scope

In:

- The job loop for all three modes, stage and job conditions (using runner-exec's evaluator), `dependencies.<job>.result`, `dependencies.<job>.outputs['<step>.<var>']`, `stageDependencies.<stage>.<job>.outputs[...]`, variable resolution order (architecture §4.3), `--var` and `--var-file`, a fresh container per job with its own workspace copy ([0038](../decisions/0038-fresh-container-per-job.md), [0040](../decisions/0040-fresh-workspace-copy-per-job.md)), job files and results under `<run-dir>/_ci/jobs/` (interfaces §6), `plan.json`, `summary.json` and the text summary (interfaces §5.3).
- Service connections per job (interfaces §13.3, [0056](../decisions/0056-local-service-connections-for-az.md), Proposed): checking every connection the plan names before the first job, and giving each mapped job its own connection's hand-off variables in its `docker compose run` environment, and no job any it isn't mapped to.
- `tests/pipeline-test.bats`: every fixture pair in interfaces §12, run through `bin/run-sandbox` with real Docker.
- Rejecting nothing new: `container:`, `services:` and `resources.containers` are already rejected by runner-plan ([0049](../decisions/0049-reject-container-jobs-and-services.md)).

Out: planning, ordering and matrix expansion (runner-plan); running steps (runner-exec); the wrapper (host-wrapper); the fixtures themselves (fixtures).

## Owns

- `bin/orchestrator/pipeline.py`
- `bin/orchestrator/report.py`
- `tests/pipeline-mode-test.bats`
- `tests/pipeline-test.bats`
- `tests/fixtures/pipeline-mode/**`

## Interface

- Python API called by `bin/run-pipeline.py`: `orchestrator.pipeline.run(plan: dict, options: dict) -> int`, returning an interfaces §4 exit code; `options` holds `vars`, `var_files`, `run_dir`, `project`, `workspace`, `image`, `packages`, `cpus` and `memory`.
- For each job it writes `job.json` into `<run-dir>/_ci/jobs/<job id>/`, starts the job's fresh container as in interfaces §3, waits for it, and reads `result.json`. Only output variables pass between jobs.
- Job files and results: interfaces §6, one folder per job id under `<run-dir>/_ci/jobs/`; each job's artifacts in `<run-dir>/<job id>/` (interfaces §10).
- Output: the text summary and `summary.json` in interfaces §5.3.
- `tests/pipeline-mode-test.bats` runs `bin/run-pipeline.py` on the host against the image, with an empty allowlist ([0050](../decisions/0050-tests-run-on-host.md)); `tests/pipeline-test.bats` uses host-wrapper's `run_sandbox` helper with real Docker.

## Acceptance

1. HR5: `run-sandbox script examples/hello.sh` exits 0 and prints the script's output.
2. HR5: `run-sandbox steps examples/steps.yml` exits 0 and prints the summary.
3. HR5: `run-sandbox pipeline` on each `examples/pipelines/*.full.yml` gives the expected `exitCode`, `result` and job results from its `tests/fixtures/pipelines/*.expected.json`, and contains each `outputContains` line. The expected results are recorded from a real ADO run for real pipelines and hand-written for synthetic ones ([0061](../decisions/0061-acceptance-pipelines-and-expected-results.md)). A pipeline whose expected file has `"requires": ["connection"]` runs only behind `require_connection` (acceptance 23).
4. HR6: the `synthetic-task` pipeline exits 3 before any step runs (no step header in the output).
5. HR8: the `synthetic-fail` pipeline exits 1 and its summary shows the failing job `Failed`.
6. Jobs run in plan order; a job whose dependency failed is `Skipped` under the default condition.
7. A job with `condition: failed()` runs after a failed dependency; one with `always()` runs either way.
8. A stage whose dependency stage failed is skipped with all its jobs, unless its condition says otherwise.
9. An output variable set with `isOutput=true` in job A is readable in job B as `dependencies.A.outputs['step.var']`, in a condition and through a job-level variable mapping.
10. The same output is readable from a later stage as `stageDependencies.Stage.A.outputs['step.var']`.
11. Matrix jobs' outputs are addressed by their planned names (`Test_linux`).
12. Variables resolve in the order of architecture §4.3: a job variable overrides a stage variable, which overrides a pipeline variable; `--var` overrides all three.
13. `--var-file` (a YAML mapping) supplies a variable group's values.
14. Each job starts in a fresh container: software one job installs with `sudo` is missing in the next, a change one job makes to `/__w/1/s` is missing in the next, `/__w/1/a`, `/__w/1/b` and `/__w/_temp` are empty at the start of each job, and the host workspace is unchanged after the run (HR7, [0038](../decisions/0038-fresh-container-per-job.md), [0040](../decisions/0040-fresh-workspace-copy-per-job.md)).
15. The summary lists every job with result and duration, and the exit code is 0 only for `Succeeded` and `SucceededWithIssues`.
16. `summary.json` and every job's `job.json` and `result.json` exist in `<run-dir>/_ci/` after the run.
17. A `deployment` job runs its flattened hook steps, and its environment is recorded, not contacted.
18. The `synthetic-blocked` pipeline's report names its unlisted host.
19. Each job's `/__w/1/a` content is kept in `<run-dir>/<job id>/` after the run, and is not visible to later jobs.
20. Before the first job, `bin/connections.py check` runs once with every distinct connection the plan names; when it exits 4, the run exits 4 and no job starts.
21. A job whose plan `connection` is set gets that connection's hand-off variables (interfaces §13.3), from `bin/connections.py export`, in its `docker compose run` environment and in no argument; a job whose `connection` is `null` gets no `CI_SANDBOX_CONN_*` variable, even when the runner's own environment has one (checked with a fake `docker` in this spec's fixtures that records the variable names each call gets).
22. Two jobs mapped to two different connections each get only their own connection's variables, and a job between them with no mapping gets none.
23. **`synthetic-azure-bash` end to end (Docker-tagged, optional):** the test calls `require_connection` (service-connections' `tests/helpers/connections.bash`), so it is skipped, and unverified, when `CI_SANDBOX_TEST_CONNECTION` is unset. When it is set, the test writes a temporary `--var-file` (mode 0600, in `$BATS_TEST_TMPDIR`, removed after the test) giving both the `DEV_` and the `PROD_` variables that connection's values, runs `run-sandbox pipeline examples/pipelines/synthetic-azure-bash.full.yml` with an image built with `INSTALL_AZCLI=true`, and gets exit 0 with `__default.Dev` and `__default.Prod` `Succeeded`, in that order. It never edits the allowlist: when the sign-in hosts aren't on it, the test fails with a message naming them. No secret value appears in `output.log` or any other file in the run folder.
24. `synthetic-azure-bash` with `--plan` and a `--var-file` holding dummy `DEV_*` and `PROD_*` values is valid; with no var file it gives one `variable-group` error per group, exit 3. This runs without Docker or credentials.

## Stress cases

1. A pipeline of 50 sequential jobs completes, and the summary lists all 50.
2. A dependency's output that was never set evaluates as an empty string, as in ADO.
3. A job canceled by Ctrl-C is `Canceled`, later jobs don't start, and the exit code is 130.
4. A stage with no jobs left after conditions is reported as `Skipped`, not as an error.
5. Two jobs setting the same output name don't overwrite each other's values.
6. A job condition referring to an unknown dependency fails validation before anything runs.
7. A very long job name keeps the summary table aligned.

## Decisions

- [0011](../decisions/0011-fully-built-yaml-primary-input.md)
- [0012](../decisions/0012-bash-only-steps.md)
- [0038](../decisions/0038-fresh-container-per-job.md) (rejects [0014](../decisions/0014-one-container-per-run.md))
- [0039](../decisions/0039-host-side-orchestrator.md)
- [0040](../decisions/0040-fresh-workspace-copy-per-job.md)
- [0049](../decisions/0049-reject-container-jobs-and-services.md)
- [0050](../decisions/0050-tests-run-on-host.md)
- [0053](../decisions/0053-run-folders-grouped-by-repository.md)
- [0057](../decisions/0057-bash-steps-call-script-files.md) (this spec's own fixtures under `tests/fixtures/pipeline-mode/` follow it)
- [0061](../decisions/0061-acceptance-pipelines-and-expected-results.md)

## Open

1. **Variable files.** Is a YAML mapping the right `--var-file` format, or `NAME=value` lines like a `.env` file?
