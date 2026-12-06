# Host wrapper

Status: Draft   Wave: 2   Depends on: sandbox-image, egress-proxy, interfaces §2, interfaces §3, interfaces §4, interfaces §9, interfaces §10

## Goal

Build `bin/run-sandbox`, the one command users run: it parses the CLI in interfaces §2, builds the images, creates the run folder, starts the proxy, runs the sandbox through Compose with the right mounts, prints the blocked-host report, stops the proxy and exits with the sandbox's exit code. It works from Git Bash, WSL, Linux and macOS. This is the Bash half of architecture §11 step 5.

## Scope

In:

- Argument parsing, path resolution to absolute host paths, the run folder (interfaces §10), the Compose calls (interfaces §3), `run.json` and `output.log`, the report (printing what `blocked-report` returns), exit codes (interfaces §4), cleanup on success, failure and Ctrl-C.
- A fake `docker` used by the tests, which records its arguments and plays back canned results, so these tests need no Docker.
- `.gitignore` entries for run folders.

Out: what runs inside the container (sandbox-image, runner-plan, runner-exec, pipeline-mode); the report's content (egress-proxy); the PowerShell wrapper (host-wrapper-ps1); end-to-end runs against real Docker (pipeline-mode's `tests/pipeline-test.bats`).

## Owns

- `bin/run-sandbox`
- `tests/wrapper-test.bats`
- `tests/helpers/wrapper.bash`
- `tests/fixtures/wrapper/**`
- `.gitignore`

## Interface

- CLI: interfaces §2. Compose calls and variables: interfaces §3. Exit codes: interfaces §4. Report: interfaces §9. Run folder: interfaces §10.
- `tests/helpers/wrapper.bash` provides `fake_docker <scenario>` (puts `tests/fixtures/wrapper/bin/docker` first on `PATH`; it appends each call's argv to `$FAKE_DOCKER_LOG` and exits as the scenario says) and `run_sandbox <args...>`. pipeline-mode's tests reuse `run_sandbox` with real Docker.

## Acceptance

1. `run-sandbox --help` prints usage naming the three modes and exits 0.
2. No mode, an unknown mode, or a missing input file exits 2 with a message, without calling `docker`.
3. HR5: `pipeline <file>` calls `docker compose ... run --rm sandbox pipeline /__w/_ci/input/<basename>`.
4. HR5: `steps <file>` and `script <file> a 'b c'` pass the mode, the container path and the script arguments unchanged.
5. `CI_SANDBOX_WORKSPACE` is the absolute path of `--workspace`, or of the default (Open 2), and `CI_SANDBOX_INPUT_DIR` is the input file's absolute folder.
6. `--var A=1 --var B=2` and `--var-file f.yml` reach the runner as interfaces §3 shows, with each var file mounted read-only under `/__w/_ci/vars/`.
7. `--packages <dir>` sets `CI_SANDBOX_PACKAGES`; `--image <name>` sets `CI_SANDBOX_IMAGE`; `--plan` is passed to the runner.
8. Images are built with `docker compose build` before the run; with `--no-build` they aren't, and missing images exit 4.
9. The proxy is started with `up -d --wait proxy` before the sandbox runs, and stopped after it, whether the run passed or failed.
10. HR8: the wrapper exits with the sandbox's exit code: 0, 1, 2, 3 and 130 pass through unchanged.
11. A proxy that fails to start (bad allowlist) exits 4, shows the proxy's messages, and doesn't run the sandbox.
12. Docker missing, or the daemon not running, exits 4 with a message saying so.
13. After the run the wrapper prints `blocked-report`'s output on stderr and saves it to `<run-dir>/blocked.txt`; with nothing blocked it prints nothing.
14. `<run-dir>` is created before the run with `proxy/`, `sandbox/` and `artifacts/`, and holds `run.json` with the fields in interfaces §10 and `output.log` with the sandbox's output.
15. The wrapper prints the run folder at the start.
16. Ctrl-C during a run stops the sandbox and the proxy and exits 130.
17. The script passes `scripts/check-shell.sh` and uses `#!/usr/bin/env bash` with `set -euo pipefail`.
18. Run folders are git-ignored.

## Stress cases

1. Paths with spaces, and relative paths with `..`, resolve to the right absolute paths.
2. An input file outside the workspace still mounts (its folder is mounted, not the workspace).
3. Two input files with the same base name in different folders don't collide.
4. On Git Bash, paths reach Docker in a form it accepts (`MSYS_NO_PATHCONV`, `cygpath -m`), checked with `require_windows`.
5. A `--var` value containing `=`, spaces or quotes reaches the runner unchanged.
6. The proxy is stopped even when `docker compose run` itself crashes.
7. A run folder that can't be created (read-only parent) exits 4 before anything starts.
8. `--var` without `=` exits 2.

## Decisions

- [0009](../decisions/0009-docker-compose-orchestration.md)
- [0010](../decisions/0010-project-name-ci-sandbox.md)
- [0008](../decisions/0008-plain-text-allowlist.md)

## Open

1. **Windows path spike.** RSR-0041 (pending merge) runs a spike on the owner's Windows machine before the wrappers are built; architecture §10 question 8 is open on `main`. Must this spec wait for it?
2. **Default workspace.** The current directory, or the top of the git repository holding the input file? Interfaces §2 proposes the current directory.
3. **Run folder location.** RSR-0045 and RSR-0047 (pending merge) put it at `runs/<repo>/<n>/` in the ci-sandbox checkout, with `--repo <name>`. Until then there is no decided location.
4. **Proxy lifetime.** RSR-0031 (pending merge) starts and stops the proxy with every run. On `main`, architecture §4.4 restarts a long-lived proxy only when the allowlist changes, and §10 question 1 is open. Interfaces §2 assumes per run.
5. **Concurrent runs.** RSR-0046 (pending merge) gives each run its own Compose project. Should the wrapper pick it?
6. **Rebuilds.** Always run `docker compose build` (cached, but slow to check), or only when the images are missing unless `--build` is given?
7. **Resource flags.** RSR-0038 (pending merge) adds `--cpus` and `--memory`. Add them to interfaces §2 once merged?
