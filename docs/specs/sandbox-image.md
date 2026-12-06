# Sandbox image

Status: Draft   Wave: 1   Depends on: shared-files, interfaces §1, interfaces §3, interfaces §4, interfaces §11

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
- Run: `docker run --rm ci-sandbox <mode> [runner options] <file> [args...]`; the entry point contract and exit codes are in interfaces §3 and §4.
- `tests/helpers/sandbox.bash` provides `run_in_image <cmd...>` (`docker run --rm --network none --entrypoint bash ci-sandbox -lc ...`, as `vsts`) and `build_image [build args...]`.
- Tests that need a runner mount a stub at `/opt/ci-sandbox/run-pipeline.py`; this spec doesn't depend on the real runner.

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
11. The entry point with mode `pipeline`, `steps` or `script` runs the runner with exactly the arguments it was given, and exits with the runner's exit code (stub runner exiting 0, 1 and 3).
12. The entry point with no mode, or an unknown mode, exits 2 and prints the message in interfaces §3, without running the runner.
13. The entry point exits 4 with `entrypoint: runner not installed` when `/opt/ci-sandbox/run-pipeline.py` is missing.
14. The runner sees every predefined variable listed in interfaces §3, with those values.
15. `/__w/1/s`, `/__w/1/a`, `/__w/1/b` and `/__w/_temp` exist and are writable by `vsts`.
16. The `Dockerfile` ends with the marked custom toolchain section from the customize-toolchain skill.
17. Building with `INSTALL_PWSH=true` and no `sandbox/toolchain/install-optional.sh` still succeeds (the hook is skipped).
18. `.gitattributes` forces `eol=lf` for `*.sh`, `*.py`, `*.conf`, `*.txt`, `Dockerfile` and `sandbox/*`.
19. The build context excludes `node_modules/`, `.git/` and `runs/` (`.dockerignore`).

## Stress cases

1. A script with CRLF line endings in `sandbox/` is converted by `.gitattributes`, and the entry point still runs (checked with `git check-attr`).
2. Arguments with spaces, quotes and `$` reach the runner unchanged.
3. The runner's exit codes 2, 3, 4 and 130 pass through the entry point unchanged.
4. `sudo` inside a step keeps `PATH` and the proxy variables.
5. The entry point is not run through a login shell that reads user profiles (`bash --noprofile --norc` semantics for the runner).
6. Building twice with no change uses the cache for every layer (no network needed the second time).
7. A workspace mounted with a different host UID is still readable by `vsts`.

## Decisions

- [0002](../decisions/0002-docker-container-as-sandbox.md)
- [0003](../decisions/0003-pin-latest-ubuntu-lts.md)
- [0004](../decisions/0004-non-root-user-with-sudo.md)
- [0007](../decisions/0007-no-tls-interception.md)
- [0014](../decisions/0014-one-container-per-run.md) (Proposed)

## Open

1. **Per-job workspace copy.** RSR-0034 (pending merge) mounts the workspace read-only at a staging path and has the container copy it into `/__w/1/s` before the first step. Is the entry point responsible for that copy? Until it merges, interfaces §1 keeps the read-write mount.
2. **Resource limits.** RSR-0038 (pending merge) limits each sandbox container to 2 CPUs and 7 GB. Set in `compose.yaml` (compose-network) or by the wrapper's `--cpus`/`--memory` (host-wrapper)?
3. **arm64.** RSR-0040 (pending merge) requires the image to build and work on `linux/amd64` and `linux/arm64`. Add that as acceptance here once merged?
4. **UID and GID of `vsts`.** Fixed (for example 1001, like hosted agents) or matched to the host user at run time, which affects files written to the workspace on Linux hosts?
