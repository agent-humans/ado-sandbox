# Runner exec

Status: Draft   Wave: 2   Depends on: runner-plan, sandbox-image, interfaces §4, interfaces §5, interfaces §6, interfaces §13

## Goal

Run one planned job: `run-job.py` reads a job file (interfaces §6), runs its `bash` steps one at a time as `bash --noprofile --norc -e -o pipefail` scripts, honoring every step property, expanding `$(var)`, evaluating step conditions, parsing `##vso` logging commands, and writes the job result with its output variables. This is the step-running half of architecture §11 step 6, and it runs inside each job's fresh container ([0038](../decisions/0038-fresh-container-per-job.md), [0039](../decisions/0039-host-side-orchestrator.md)); the job loop is pipeline-mode, on the host.

## Scope

In:

- `run-job.py` and its modules: step scripts, `env`, `workingDirectory`, `timeoutInMinutes`, `continueOnError`, `enabled`, `condition`, `displayName`.
- `$(var)` macro expansion in step bodies; step-scoped job variables (`SYSTEM_JOBNAME`, `AGENT_JOBNAME`, `SYSTEM_JOBDISPLAYNAME`) exported as environment variables in ADO's upper-case, `.`-to-`_` form.
- The condition expression evaluator for the whole grammar in architecture §4.3, given a context; pipeline-mode reuses it for stage and job conditions.
- Logging commands: `##vso[task.setvariable]` (with `isOutput`, `isSecret`, `isReadOnly`), `##vso[task.logissue]`, `##vso[task.complete]`; readable `##[group]`, `##[endgroup]`, `##[error]`, `##[warning]`, `##[section]`.
- `checkout: self` (no-op: `entrypoint.sh` has already copied the workspace into `/__w/1/s`) and `checkout: none` (no-op: `/__w/1/s` was left empty; the job file's `checkout` field, interfaces §3 and §6, [0040](../decisions/0040-fresh-workspace-copy-per-job.md)).

Out: loading, validating and planning (runner-plan); the job loop, stage and job conditions, dependency outputs between jobs, the run summary (pipeline-mode); predefined run-level variables (sandbox-image's `ado-env.sh`).

## Owns

- `sandbox/run-job.py`
- `sandbox/runner/__init__.py`
- `sandbox/runner/job.py`
- `sandbox/runner/expand.py`
- `sandbox/runner/conditions.py`
- `sandbox/runner/logcmd.py`
- `tests/runner-exec-test.bats`
- `tests/fixtures/runner-exec/**`

## Interface

- `run-job.py <job.json> <result.json>`; schemas and exit codes in interfaces §6.
- Python API for pipeline-mode, imported on the host from `sandbox/runner/` (runner-plan's Interface): `runner.conditions.evaluate(expr: str, context: dict) -> bool`, where `context` has `variables`, `dependencies`, `stageDependencies` and the current `status` (`Succeeded`, `SucceededWithIssues`, `Failed`, `Canceled`).
- Step output is streamed line by line to stdout as it is produced, with logging commands rendered (interfaces §5.3 step headers).
- Tests run `run-job.py` on the host with temporary `directories`, and in the image as `vsts` for the docker-tagged cases.

## Acceptance

1. A job with two passing steps writes `result: Succeeded`, two step results with `exitCode` 0, and `run-job.py` exits 0.
2. HR8: a step that exits 3 fails the job: step `exitCode` 3, `result: Failed`, later steps with the default condition are `Skipped`, exit 1.
3. A step body runs with `-e -o pipefail`: `false | true` fails the step, and a failing command mid-script stops it.
4. A step with `continueOnError: true` that fails makes the job `SucceededWithIssues`, and later steps run.
5. A step with `enabled: false` is `Skipped` and doesn't run.
6. A step with `condition: failed()` runs only after an earlier failure; `always()` runs either way; `succeededOrFailed()` runs unless canceled.
7. Conditions evaluate `eq`, `ne`, `and`, `or`, `not`, `variables['x']` and `variables.x`, with ADO's case-insensitive string comparison.
8. `env:` values reach the step; `workingDirectory` sets its current directory; the default is `/__w/1/s`.
9. A step exceeding `timeoutInMinutes` is killed and fails (tested with a fractional timeout).
10. `$(Var)` is replaced with the job variable `Var`; an undefined `$(Missing)` stays as written; `$$(x)` stays literal.
11. Job variables are exported as environment variables: `Build.Configuration` as `BUILD_CONFIGURATION`.
12. `##vso[task.setvariable variable=x]42` makes `$(x)` and `$X` equal `42` in later steps, not in the current one.
13. `##vso[task.setvariable variable=v;isOutput=true]1.2` in a step named `setvars` puts `setvars.v` = `1.2` in `outputs`.
14. `##vso[task.setvariable variable=s;issecret=true]hunter2` makes later output of `hunter2` print as `***`, and the secret isn't exported as an environment variable unless mapped through `env:`.
15. Values in the job file's `secrets` list are masked the same way.
16. `##vso[task.logissue type=warning]msg` adds an issue; `type=error` adds an error issue and doesn't by itself fail the step.
17. `##vso[task.complete result=SucceededWithIssues]` and `result=Failed` set the step result.
18. `##[group]Title` and `##[endgroup]` render as a readable group; `##[error]x` and `##[warning]x` render with a marker.
19. `checkout: self` succeeds without changing `/__w/1/s`; `checkout: none` succeeds and is reported as a step.
20. In the image, steps run as `vsts` with `sudo -n true` working (HR7).
21. `script` mode's step (`filePath` plus `arguments`) runs the script with those arguments.
22. The values of the service-connection secrets listed in interfaces §13.5 are masked as `***` in step output, and never written to `result.json`.

## Stress cases

1. A step printing 100 MB of output streams without buffering it all in memory.
2. A step that never prints a newline still has its output shown and parsed at exit.
3. A malformed logging command (`##vso[task.setvariable]` with no `variable=`) prints a warning and is otherwise ignored.
4. A logging command not in Scope (for example `##vso[task.prependpath]`) is handled as Open 1 decides, never silently.
5. A step that spawns a background process that outlives it: the step still ends and the process is killed at job end.
6. A step killed by a signal records a non-zero `exitCode` (128 + signal).
7. A variable value with newlines, `;` or `]` round-trips through `task.setvariable` escaping.
8. Nested `$(a)` where `a` is `$(b)` expands once, as ADO does.
9. A step's `workingDirectory` that doesn't exist fails that step with a clear message.
10. A condition with a syntax error fails the job before the step runs, naming the condition.

## Decisions

- [0012](../decisions/0012-bash-only-steps.md)
- [0004](../decisions/0004-non-root-user-with-sudo.md)
- [0011](../decisions/0011-fully-built-yaml-primary-input.md)
- [0038](../decisions/0038-fresh-container-per-job.md)
- [0039](../decisions/0039-host-side-orchestrator.md)
- [0040](../decisions/0040-fresh-workspace-copy-per-job.md)
- [0057](../decisions/0057-bash-steps-call-script-files.md) (this spec's own fixtures under `tests/fixtures/runner-exec/` follow it: each step calls a small script next to the fixture)

## Open

1. **Other logging commands.** `task.prependpath`, `task.setsecret`, `task.uploadfile`, `artifact.upload`, `build.addbuildtag`, `build.updatebuildnumber`: emulate (prependpath, setsecret), ignore with a warning, or fail the step?
2. **Job timeout.** Enforce the job-level `timeoutInMinutes` (default 60 on hosted agents) here or in pipeline-mode?
