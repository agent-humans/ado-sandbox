# 0039. Orchestrate jobs from the host in Python

- **Date:** 2026-11-28
- **Area:** pipeline
- **Deciders:** Repository owner
- **Supersedes:** none

## Context

A fresh container per job ([0038](0038-fresh-container-per-job.md)) needs something outside the containers to plan the jobs, start one container per job and pass output variables between them. It could live in the two host wrappers (Bash and PowerShell), or in one Python program on the host. The sandbox itself must never get the Docker socket.

## Decision

- **`bin/run-pipeline.py`** runs on the host. It loads the input for all three modes, validates it, prints the plan (`--plan` stops there and needs no Docker), and then, for each job in order: evaluates the job's condition, resolves its variables, starts one sandbox container for it through `docker compose run --rm`, collects its result, output variables and artifacts, and finally prints the summary and sets the exit code.
- **`sandbox/run-job.py`** runs inside each job's container, as `vsts`. It reads the job description the orchestrator wrote (steps and resolved variables), runs the steps, parses logging commands, and writes the job's result and output variables back to a per-job folder mounted from the host.
- `bin/run-sandbox` and `bin/run-sandbox.ps1` stay thin: they start and stop the proxy ([0037](0037-proxy-per-run.md)), call `bin/run-pipeline.py`, print the blocked-host report and pass on its exit code.
- Both programs use only the standard library and pyyaml.

## Consequences

- One implementation of the orchestration, shared by both wrappers.
- The host needs Python 3.12+ and pyyaml to run anything. `scripts/doctor.sh` already reports both.
- `--plan` runs entirely on the host, so the runner tests need no Docker.
- The path from `sandbox/run-pipeline.py` to `bin/run-pipeline.py` changes in the docs; the old path is a stale term.

## Alternatives considered

- **Orchestration in the wrappers.** No Python needed on the host, but written twice, in Bash and PowerShell, which would drift.
- **An orchestrator container with the Docker socket.** Rejected: a container with Docker access is close to root on the host.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-11-28: Accepted
