# Pipeline mode

Status: Draft   Wave: 3   Depends on: runner-exec, compose-network, host-wrapper, fixtures, interfaces §4, interfaces §5, interfaces §6, interfaces §10, interfaces §12

## Goal

Run a whole plan: `runner.pipeline.run` takes the plan from runner-plan and runs its jobs one at a time in plan order, evaluating stage and job conditions against earlier results, layering variables, passing output variables between jobs and stages, resetting per-job folders, and printing the summary with the right exit code. Then prove the primary goal: every pipeline in `examples/pipelines/` runs end to end through `run-sandbox` and matches its expected result. This is architecture §11 step 7 and the "Done means" line.

## Scope

In:

- The job loop for all three modes, stage and job conditions (using runner-exec's evaluator), `dependencies.<job>.result`, `dependencies.<job>.outputs['<step>.<var>']`, `stageDependencies.<stage>.<job>.outputs[...]`, variable resolution order (architecture §4.3), `--var` and `--var-file`, per-job folder reset, job files and results under `/__w/_ci/run/jobs/` (interfaces §6), `plan.json`, `summary.json` and the text summary (interfaces §5.3).
- `tests/pipeline-test.bats`: every fixture pair in interfaces §12, run through `bin/run-sandbox` with real Docker.
- The job isolation model, once Open 1 is decided.

Out: planning, ordering and matrix expansion (runner-plan); running steps (runner-exec); the wrapper (host-wrapper); the fixtures themselves (fixtures).

## Owns

- `sandbox/runner/pipeline.py`
- `sandbox/runner/report.py`
- `tests/pipeline-mode-test.bats`
- `tests/pipeline-test.bats`
- `tests/fixtures/pipeline-mode/**`

## Interface

- Python API called by `run-pipeline.py`: `runner.pipeline.run(plan: dict, options: dict) -> int`, returning an interfaces §4 exit code; `options` holds `vars`, `var_files` and `run_dir`.
- Job files and results: interfaces §6, one folder per job id under `/__w/_ci/run/jobs/`.
- Output: the text summary and `summary.json` in interfaces §5.3.
- `tests/pipeline-mode-test.bats` runs `run-pipeline.py` in the image (no proxy needed); `tests/pipeline-test.bats` uses host-wrapper's `run_sandbox` helper with real Docker.

## Acceptance

1. HR5: `run-sandbox script examples/hello.sh` exits 0 and prints the script's output.
2. HR5: `run-sandbox steps examples/steps.yml` exits 0 and prints the summary.
3. HR5: `run-sandbox pipeline` on each `examples/pipelines/*.full.yml` gives the expected `exitCode`, `result` and job results from its `tests/fixtures/pipelines/*.expected.json`, and contains each `outputContains` line.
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
14. `/__w/1/a`, `/__w/1/b` and `/__w/_temp` are empty at the start of each job.
15. The summary lists every job with result and duration, and the exit code is 0 only for `Succeeded` and `SucceededWithIssues`.
16. `summary.json` and every job's `job.json` and `result.json` exist in `<run-dir>/sandbox/` after the run.
17. A `deployment` job runs its flattened hook steps, and its environment is recorded, not contacted.
18. The `synthetic-blocked` pipeline's report names its unlisted host.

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
- [0014](../decisions/0014-one-container-per-run.md) (Proposed)

## Open

1. **Job isolation.** 0014 (Proposed) runs all jobs in one container; RSR-0032, RSR-0033 and RSR-0034 (pending merge) give each job a fresh container started by a host-side orchestrator, with a fresh workspace copy, and only output variables passing between jobs. That changes this spec's Owns (the loop moves to `bin/`) and acceptance 14. Which model is built?
2. **Results fidelity.** Should acceptance 3 compare against results recorded from real ADO runs (fixtures Open 3)?
3. **Variable files.** Is a YAML mapping the right `--var-file` format, or `NAME=value` lines like a `.env` file?
