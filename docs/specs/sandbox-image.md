# Sandbox image

Status: Draft   Wave: 1   Depends on: shared-files, interfaces §1, interfaces §3, interfaces §4, interfaces §11, interfaces §13

## Goal

Build the `ci-sandbox` image from the repository's `Dockerfile`: pinned Ubuntu LTS, the base toolchain, the `vsts` step user with passwordless sudo, the proxy settings, the optional-tools hook and the entry point that hands the mode and input to the runner as `vsts`. This is architecture §11 step 3.

## Scope

In:

- `Dockerfile` layers 1, 2, 4, 5 and 6 of architecture §4.1, and the layer 3 hook from interfaces §11 (the args and the hook call, not the installers).
- `sandbox/entrypoint.sh` and `sandbox/ado-env.sh` (interfaces §3).
- Proxy settings: the six proxy variables, `/etc/apt/apt.conf.d/99proxy`, the system gitconfig `http.proxy`, `Defaults env_keep` for sudo.
- `.gitattributes` with the `eol=lf` rules from `AGENTS.md` Conventions, and `.dockerignore`.
- A test helper that runs a command in the image with `--network none`.

Out: the installers behind the build args (toolchain-args); the proxy image (egress-proxy); `compose.yaml` and the network boundary (compose-network); the runner (runner-plan, runner-exec, pipeline-mode).

## Owns

- `Dockerfile`
- `.dockerignore`
- `.gitattributes`
- `sandbox/entrypoint.sh`
- `sandbox/ado-env.sh`
- `sandbox/toolchain/.gitkeep`
- `tests/sudo-test.bats`
- `tests/image-test.bats`
- `tests/helpers/sandbox.bash`

## Interface

- Build: `docker build -t ci-sandbox .` from the repository root, with the args in interfaces §11.
- Run: one container per job, started on the host by `bin/run-pipeline.py` ([0038](../decisions/0038-fresh-container-per-job.md), [0039](../decisions/0039-host-side-orchestrator.md)), with the workspace at `/__w/_ci/source` (read-only) and the job folder at `/__w/_ci/job`; the entry point takes no arguments. Its contract and exit codes are in interfaces §3 and §4.
- The CPU and memory limits (2 CPUs, 7 GB by default) are set by `compose.yaml` from the runner's variables (interfaces §3, §7; [0044](../decisions/0044-hosted-agent-resource-limits.md)), not by the image.
- `tests/helpers/sandbox.bash` provides `run_in_image <cmd...>` (`docker run --rm --network none --entrypoint bash ci-sandbox -lc ...`, as `vsts`) and `build_image [build args...]`.
- Tests that need a job runner mount a stub at `/opt/ci-sandbox/run-job.py`; this spec doesn't depend on the real one.

## Acceptance

1. HR4: the `Dockerfile`'s `FROM` is `ubuntu:26.04`, and `/etc/os-release` in the image says `VERSION_ID="26.04"`.
2. `docker build` succeeds with no build args.
3. The base packages from architecture §4.1 are on `PATH` in the image: `bash`, `sudo`, `git`, `jq`, `curl`, `wget`, `zip`, `unzip`, `python3`, and `python3 -c 'import yaml'` succeeds.
4. HR7: commands run by the entry point run as `vsts`: `id -un` prints `vsts` and `id -u` is not 0.
5. HR7: as `vsts`, `sudo -n true` succeeds.
6. HR7: `/etc/sudoers.d/vsts` grants `NOPASSWD: ALL`, and `visudo -c` passes.
7. As `vsts`, `sudo dpkg -i` installs a small `.deb` built inside the test with `dpkg-deb`.
8. `HTTP_PROXY`, `HTTPS_PROXY`, `NO_PROXY` and their lowercase forms are set to the values in interfaces §1 for `vsts`.
9. `sudo env` still shows the proxy variables.
10. `apt-config dump` shows `Acquire::http::Proxy "http://proxy:3128"`, and `git config --system http.proxy` prints the same URL.
11. The entry point runs `run-job.py /__w/_ci/job/job.json /__w/_ci/job/result.json` as `vsts`, and exits with its exit code (stub job runner exiting 0, 1 and 2).
12. The entry point exits 2 with the message in interfaces §3, without running the job runner, when `/__w/_ci/job/job.json` is missing.
13. The entry point exits 4 with `entrypoint: job runner not installed` when `/opt/ci-sandbox/run-job.py` is missing.
14. The job runner sees every predefined variable listed in interfaces §3, with those values.
15. `/__w/1/s`, `/__w/1/a`, `/__w/1/b` and `/__w/_temp` exist and are writable by `vsts`.
16. The `Dockerfile` ends with the marked custom toolchain section from the customize-toolchain skill.
17. Building with `INSTALL_PWSH=true` and no `sandbox/toolchain/install-optional.sh` still succeeds (the hook is skipped).
18. `.gitattributes` forces `eol=lf` for `*.sh`, `*.py`, `*.conf`, `*.txt`, `Dockerfile` and `sandbox/*`.
19. The build context excludes `node_modules/`, `.git/` and `runs/` (`.dockerignore`).
20. With a workspace mounted read-only at `/__w/_ci/source`, the entry point copies it into `/__w/1/s`, owned by `vsts`, before the job runner starts; a step's change to `/__w/1/s` leaves the mounted workspace unchanged ([0040](../decisions/0040-fresh-workspace-copy-per-job.md)).
21. With `"checkout": "none"` in the job file, `/__w/1/s` exists and is empty.
22. The image builds on `linux/amd64` and `linux/arm64`, natively or with `docker buildx build --platform`, and acceptance 1 to 7 pass on both; `AGENT_OSARCHITECTURE` is `X64` or `ARM64` to match ([0046](../decisions/0046-native-builds-amd64-arm64.md)).
23. When `CI_SANDBOX_CONN_NAME` is set (the job is mapped to a connection), the entry point sources `/opt/ci-sandbox/connections/env.sh` and runs `/opt/ci-sandbox/connections/login.sh` as `vsts` after copying the workspace and before the job runner, and exits 4 without running the job runner when the login fails (stub hook scripts). When it is unset, neither runs (interfaces §13.4).
24. `id -u vsts` and `id -g vsts` print `1001`, and `id -gn vsts` prints `vsts` ([0060](../decisions/0060-fixed-vsts-uid-and-run-folder-cleanup.md)). The IDs are set in the `Dockerfile` at build time; the entry point changes no user or group ID at run time (checked by running a job with a host workspace owned by another UID: `vsts` is still 1001).
25. A file a step writes to `/__w/1/a` is owned by `1001:1001` on the bind-mounted host folder (on a Linux Docker engine).

## Stress cases

1. A script with CRLF line endings in `sandbox/` is converted by `.gitattributes`, and the entry point still runs (checked with `git check-attr`).
2. A workspace path or file name with spaces, quotes and `$` is copied into `/__w/1/s` unchanged.
3. The job runner's exit codes 1, 2, 4 and 130 pass through the entry point unchanged.
4. `sudo` inside a step keeps `PATH` and the proxy variables.
5. The entry point is not run through a login shell that reads user profiles (`bash --noprofile --norc` semantics for the runner).
6. Building twice with no change uses the cache for every layer (no network needed the second time).
7. A workspace mounted with a different host UID is still copied, and the copy is owned by `vsts`.
8. A workspace with symlinks, empty folders and files that only root can read on the host is copied without failing the job.
9. If the base image already has a user or group with ID 1001 (Ubuntu images since 24.04 ship a default `ubuntu` user, at 1000), the build still gives `vsts` UID and GID 1001, removing or renumbering any clashing user or group, and fails rather than silently picking another ID.

## Decisions

- [0002](../decisions/0002-docker-container-as-sandbox.md)
- [0003](../decisions/0003-pin-latest-ubuntu-lts.md)
- [0004](../decisions/0004-non-root-user-with-sudo.md)
- [0007](../decisions/0007-no-tls-interception.md)
- [0038](../decisions/0038-fresh-container-per-job.md) (rejects [0014](../decisions/0014-one-container-per-run.md))
- [0039](../decisions/0039-host-side-orchestrator.md)
- [0040](../decisions/0040-fresh-workspace-copy-per-job.md)
- [0044](../decisions/0044-hosted-agent-resource-limits.md)
- [0046](../decisions/0046-native-builds-amd64-arm64.md)
- [0060](../decisions/0060-fixed-vsts-uid-and-run-folder-cleanup.md)

## Open

None.
