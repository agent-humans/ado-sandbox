# Host wrapper

Status: Draft   Wave: 2   Depends on: sandbox-image, egress-proxy, interfaces §1, interfaces §2, interfaces §4, interfaces §5, interfaces §9, interfaces §10, interfaces §13

## Goal

Build `bin/run-sandbox`, the one command users run: it parses the CLI in interfaces §2, builds the images, picks the run's Compose project, creates the run folder, starts the run's proxy, runs `bin/run-pipeline.py` on the host (which starts one sandbox container per job), prints the blocked-host report, removes the run's project on every exit path and exits with the runner's exit code. It works from Git Bash, WSL, Linux and macOS. This is the Bash half of architecture §11 step 5. It is built after the Windows path spike ([0047](../decisions/0047-windows-path-spike.md)), whose findings go into architecture §4.4 and may change acceptance 4 and stress case 4.

## Scope

In:

- Argument parsing, path resolution to absolute host paths, the Compose project choice (interfaces §1), the run folder (interfaces §10), the proxy's start and removal (interfaces §2), the runner call (interfaces §5), `run.json` and `output.log`, the report (printing what `blocked-report` returns), exit codes (interfaces §4), cleanup on success, failure and Ctrl-C.
- A fake `docker` used by the tests, which records its arguments and plays back canned results, so these tests need no Docker.
- `.gitignore` entries for run folders.
- `run-sandbox clean` (interfaces §2, [0060](../decisions/0060-fixed-vsts-uid-and-run-folder-cleanup.md)): removing run folders, with a throwaway container for files written by `vsts` (UID 1001) that the host user can't delete on a Linux host.

Out: the runner and what it starts, including each job's `docker compose run` (runner-plan, pipeline-mode), and what runs inside the container (sandbox-image, runner-exec); the report's content (egress-proxy); the PowerShell wrapper (host-wrapper-ps1); end-to-end runs against real Docker (pipeline-mode's `tests/pipeline-test.bats`).

## Owns

- `bin/run-sandbox`
- `tests/wrapper-test.bats`
- `tests/helpers/wrapper.bash`
- `tests/fixtures/wrapper/**`
- `.gitignore`

## Interface

- CLI: interfaces §2. Project: interfaces §1. Runner call: interfaces §5. Exit codes: interfaces §4. Report: interfaces §9. Run folder: interfaces §10.
- The wrapper runs `python3 "${CI_SANDBOX_RUNNER:-<checkout>/bin/run-pipeline.py}"`. Tests point `CI_SANDBOX_RUNNER` at a stub that records its arguments and exits as the scenario says.
- `tests/helpers/wrapper.bash` provides `fake_docker <scenario>` (puts `tests/fixtures/wrapper/bin/docker` first on `PATH`; it appends each call's argv to `$FAKE_DOCKER_LOG` and exits as the scenario says) and `run_sandbox <args...>`. pipeline-mode's tests reuse `run_sandbox` with real Docker.

## Acceptance

1. `run-sandbox --help` prints usage naming the three modes and exits 0.
2. No mode, an unknown mode, or a missing input file exits 2 with a message, without calling `docker`.
3. HR5: `pipeline <file>` runs `bin/run-pipeline.py pipeline` with the input's absolute host path, and `--project`, `--run-dir` and `--workspace` as interfaces §5 says.
4. HR5: `steps <file>` and `script <file> a 'b c'` pass the mode, the absolute input path and the script arguments to the runner unchanged.
5. `--workspace` is passed as an absolute path; with no `--workspace`, the default (Open 1) is used.
6. `--var A=1 --var B=2` and `--var-file f.yml` reach the runner unchanged, with the var file as an absolute host path.
7. `--packages <dir>`, `--image <name>`, `--cpus <n>` and `--memory <size>` reach the runner; `--plan` is passed to the runner, and with `--plan` no project, proxy or run folder is created.
8. Images are built with `docker compose build` before the run; with `--no-build` they aren't, and missing images exit 4.
9. The proxy is started with `docker compose -p <project> up -d --wait proxy` before the runner runs, and the project is removed with `docker compose -p <project> down` after it, whether the run passed, failed or was interrupted ([0037](../decisions/0037-proxy-per-run.md)).
10. HR8: the wrapper exits with the runner's exit code: 0, 1, 2, 3 and 130 pass through unchanged.
11. A proxy that fails to start (bad allowlist) exits 4, shows the proxy's messages, and doesn't run the runner.
12. Docker missing, or the daemon not running, exits 4 with a message saying so.
13. After the run the wrapper prints `blocked-report`'s output on stderr and saves it to `<run-dir>/blocked.txt`; with nothing blocked it prints nothing.
14. `<run-dir>` is created before the run with `proxy/` and `_ci/`, and holds `run.json` with the fields in interfaces §10 and `output.log` with the run's output.
15. The wrapper prints the run folder at the start.
16. Ctrl-C during a run stops the runner, removes the project (proxy, networks and any job container) and exits 130.
17. The script passes `scripts/check-shell.sh` and uses `#!/usr/bin/env bash` with `set -euo pipefail`.
18. Run folders are git-ignored.
19. With no `--cpus` or `--memory`, the runner gets none, so each job gets 2 CPUs and 7 GB ([0044](../decisions/0044-hosted-agent-resource-limits.md)).
20. The wrapper picks the first project of `ci-sandbox`, `ci-sandbox-2`, ... that isn't running (fake `docker compose ls`), uses it as `-p` for every Compose call, and prints it ([0052](../decisions/0052-own-compose-project-per-concurrent-run.md)).
21. `<run-dir>` is `runs/<repo>/<n>/` in the ci-sandbox checkout: `<repo>` is `--repo <name>`, or else the workspace's git repository name made safe for a folder name; `<n>` is that repository's highest existing number plus one, starting at 1 ([0053](../decisions/0053-run-folders-grouped-by-repository.md)).
22. `--connections <file>` passes the mapping file (interfaces §13.2) to the runner as `--connections <absolute host path>`, with or without `--plan`; a missing or unreadable mapping file exits 2 without calling `docker`. The wrapper never reads a connection file and never sets a `CI_SANDBOX_CONN_*` variable itself. When the mapping names an unknown job or a connection with no file (the runner exits 3), or a connection that fails `bin/connections.py check` (the runner exits 4), the wrapper exits with that code, no step has run, and the project is removed. No connection value appears in `run.json`, `output.log` or any `docker` argument.
23. `run-sandbox clean <repo>/<n>` removes that run folder, `clean <repo>` every run folder of that repository, and `clean --all` every folder under `runs/`; it prints each folder it removed and exits 0. Other run folders are untouched.
24. When everything can be removed on the host, `clean` calls no `docker` (fake `docker` records no call).
25. When files are left that the host user can't delete (a folder made read-only in the test, standing in for files owned by UID 1001), `clean` runs exactly one `docker run --rm --network none --user 0:0` with the `ci-sandbox` image (or `--image`) and one volume, the absolute path of the folder being removed; it starts no proxy, creates no Compose project and passes no other mount.
26. `clean` with no argument, an argument that doesn't match interfaces §2, a `..` segment, an absolute path, or a run that doesn't exist exits 2 and removes nothing.
27. `clean` of a run whose `run.json` has no `endedAt` while its Compose project is listed by `docker compose ls` exits 2, naming the project, and removes nothing.
28. When a container is needed and Docker is missing, or the image doesn't exist, `clean` exits 4 with a message, and what it already removed on the host stays removed.

## Stress cases

1. Paths with spaces, and relative paths with `..`, resolve to the right absolute paths.
2. An input file outside the workspace is still read (the runner reads it on the host).
3. Two runs started at once get different projects and different run numbers.
4. On Git Bash, paths reach Docker in a form it accepts (`MSYS_NO_PATHCONV`, `cygpath -m`), checked with `require_windows`.
5. A `--var` value containing `=`, spaces or quotes reaches the runner unchanged.
6. The project is removed even when the runner itself crashes.
7. A run folder that can't be created (read-only parent) exits 4 before anything starts.
8. `--var` without `=` exits 2.
9. `clean` can't be led outside `runs/`: a symlink inside a run folder pointing outside `runs/` is removed as a link, and its target is untouched; a `<repo>` that is itself a symlink to a folder outside `runs/` is refused with exit 2.
10. `clean` on a run folder holding thousands of files, names with spaces, quotes and `$`, and a read-only nested folder removes everything, and the folder no longer exists.
11. **Real cleanup (Docker-tagged, Linux engine):** after a container running as UID 1001 writes a read-only folder of files into a run folder (`docker run --user 1001:1001` with the folder mounted), which a non-root host user can't delete with `rm -rf`, `run-sandbox clean <repo>/<n>` run as that user removes it.

## Decisions

- [0009](../decisions/0009-docker-compose-orchestration.md)
- [0010](../decisions/0010-project-name-ci-sandbox.md)
- [0008](../decisions/0008-plain-text-allowlist.md)
- [0037](../decisions/0037-proxy-per-run.md)
- [0039](../decisions/0039-host-side-orchestrator.md)
- [0044](../decisions/0044-hosted-agent-resource-limits.md)
- [0047](../decisions/0047-windows-path-spike.md)
- [0052](../decisions/0052-own-compose-project-per-concurrent-run.md)
- [0053](../decisions/0053-run-folders-grouped-by-repository.md)
- [0060](../decisions/0060-fixed-vsts-uid-and-run-folder-cleanup.md)

## Open

1. **Default workspace** (architecture §10 question 1). The git repository holding the current directory, the one holding the pipeline file, the current directory itself, or only `--workspace <dir>`? The default `<repo>` name of the run folder depends on it ([0053](../decisions/0053-run-folders-grouped-by-repository.md)).
2. **Rebuilds.** Always run `docker compose build` (cached, but slow to check), or only when the images are missing unless `--build` is given?
