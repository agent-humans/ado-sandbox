# Interfaces

**Status:** Draft. Contracts for planned work; nothing here is built yet.
**Last updated:** 2026-12-13

The shared contracts every spec in this folder builds against. A spec names the sections it depends on as `interfaces §N` on its `Depends on:` line. Changing a section here changes every spec that depends on it, so it needs the owner's review like a spec change. Values marked **(Open: spec)** are proposals; the named spec's Open list holds the question. `HRn` is `AGENTS.md` hard requirement n.

## 1. Paths and names

| Name | Value |
| --- | --- |
| Sandbox image | `ci-sandbox` (`--image` may name a derived image) |
| Proxy image | `ci-sandbox-proxy` |
| Compose project | One per run: the first free name of `ci-sandbox`, `ci-sandbox-2`, `ci-sandbox-3`, ..., chosen by the wrapper when the run starts and printed ([0052](../decisions/0052-own-compose-project-per-concurrent-run.md)). `<project>` below |
| Compose services | `sandbox`, `proxy` |
| Networks | `sandbox-internal` (`internal: true`), `egress` (bridge) |
| Proxy address, as the sandbox sees it | `http://proxy:3128` |
| Step user | `vsts`, UID 1001 and GID 1001 (group `vsts`), fixed at build time and never remapped ([0060](../decisions/0060-fixed-vsts-uid-and-run-folder-cleanup.md)), home `/home/vsts`, `NOPASSWD: ALL` in `/etc/sudoers.d/vsts` |
| Sandbox code in the image | `/opt/ci-sandbox/` (copy of `sandbox/`) |
| Runner (orchestrator) | `bin/run-pipeline.py`, on the host ([0039](../decisions/0039-host-side-orchestrator.md)) |
| Job runner | `/opt/ci-sandbox/run-job.py`, in each job's container |

Container paths:

| Path | ADO variable | Source | Mode |
| --- | --- | --- | --- |
| `/__w/_ci/source` | none | Host workspace; only `entrypoint.sh` reads it ([0040](../decisions/0040-fresh-workspace-copy-per-job.md)) | ro |
| `/__w/1/s` | `BUILD_SOURCESDIRECTORY`, `SYSTEM_DEFAULTWORKINGDIRECTORY` | container-local copy of `/__w/_ci/source`, owned by `vsts`, made by `entrypoint.sh` before the first step; discarded with the container | rw |
| `/__w/_ci/job` | none | `<run-dir>/_ci/jobs/<job id>/`: `job.json` in, `result.json` out (§6) | rw |
| `/__w/1/a` | `BUILD_ARTIFACTSTAGINGDIRECTORY` | `<run-dir>/<job id>/`, kept after the run (§10) | rw |
| `/__w/1/b` | `BUILD_BINARIESDIRECTORY` | container-local | rw |
| `/__w/_temp` | `AGENT_TEMPDIRECTORY` | container-local | rw |
| `/packages` | none | `--packages <dir>` | ro, optional |

Each job runs in a fresh container, removed when the job ends ([0038](../decisions/0038-fresh-container-per-job.md)). The host workspace is never changed; only each job's `/__w/1/a` comes back.

## 2. Host wrapper CLI

```text
run-sandbox pipeline <file.yml>        [options]
run-sandbox steps    <file.yml>        [options]
run-sandbox script   <file.sh> [args...]   (options go before the mode)
run-sandbox [options] <mode> <file> [args...]
run-sandbox clean <repo>[/<n>] | --all   remove run folders (§10); see below

Options:
  --workspace <dir>     host folder mounted read-only at /__w/_ci/source (default: Open: host-wrapper)
  --repo <name>         names the run folder group, runs/<name>/ (default: the workspace's git repository name)
  --var NAME=value      repeatable; passed to the runner
  --var-file <file>     repeatable; YAML mapping of NAME: value; read by the runner on the host
  --packages <dir>      mounted read-only at /packages
  --image <name>        sandbox image to run (default ci-sandbox)
  --connections <file>  mapping file of job ids to service connections; each mapped job signs in before its first step (§13; Proposed)
  --cpus <n>            CPU limit per job container (default 2)
  --memory <size>       memory limit per job container (default 7g)
  --plan                validate and print the plan JSON (§5); run nothing
  --no-build            don't build images; fail with exit 4 if they are missing
  -h, --help            usage on stdout, exit 0
```

**`clean`** ([0060](../decisions/0060-fixed-vsts-uid-and-run-folder-cleanup.md)) removes run folders: `clean <repo>/<n>` one run, `clean <repo>` every run of that repository, `clean --all` everything under `runs/`. The argument must match `^[A-Za-z0-9._-]+(/[0-9]+)?$`, contain no `..` segment, and name an existing folder under `runs/`; otherwise it exits 2 and removes nothing. It first removes what it can on the host; anything left (files written by `vsts`, UID 1001, that the host user can't delete) it removes with a throwaway container: `docker run --rm --network none --user 0:0 -v <abs folder>:/target <image> ...`, with the `ci-sandbox` image (or `--image`), mounting only the folder being removed. It refuses, with exit 2, a run whose `run.json` has no `endedAt` while its Compose project is still running. It prints each folder it removed, and exits 0; 4 when a container is needed and Docker or the image is missing. It never touches anything outside `runs/`, starts no proxy and creates no project.

`bin/run-sandbox` (Bash) and `bin/run-sandbox.ps1` take the same arguments, print the same output and return the same exit codes. Both resolve every path to an absolute host path before calling Compose.

Order of work (architecture §4.4 and §5): build images unless `--no-build` (`docker compose build`), choose `<project>` (§1), create `<run-dir>` (§10), start the proxy (`docker compose -p <project> up -d --wait proxy`), run `bin/run-pipeline.py` on the host (§5), which starts one sandbox container per job (§3), print the blocked-host report (§9), remove the project (`docker compose -p <project> down`) on every exit path, including failure and interruption ([0037](../decisions/0037-proxy-per-run.md)), and exit with the runner's exit code (§4). The proxy reads the allowlist when it starts, so each run uses the file as it is then.

## 3. Calling a job's sandbox container

`bin/run-pipeline.py` starts one container per job ([0038](../decisions/0038-fresh-container-per-job.md), [0039](../decisions/0039-host-side-orchestrator.md)). For each job it writes `job.json` (§6) into the job's folder, sets these variables, which `compose.yaml` reads, and runs one command:

| Variable | Meaning | Default in `compose.yaml` |
| --- | --- | --- |
| `CI_SANDBOX_WORKSPACE` | Absolute host workspace path, mounted read-only at `/__w/_ci/source` | none (required) |
| `CI_SANDBOX_RUN_DIR` | Absolute `<run-dir>` (§10); the proxy writes its log there | none (required) |
| `CI_SANDBOX_JOB_DIR` | Absolute `<run-dir>/_ci/jobs/<job id>`, mounted at `/__w/_ci/job` | none (required) |
| `CI_SANDBOX_ARTIFACTS_DIR` | Absolute `<run-dir>/<job id>`, mounted at `/__w/1/a` | none (required) |
| `CI_SANDBOX_IMAGE` | Sandbox image | `ci-sandbox` |
| `CI_SANDBOX_CPUS` | CPU limit for the job's container | `2` ([0044](../decisions/0044-hosted-agent-resource-limits.md)) |
| `CI_SANDBOX_MEMORY` | Memory limit for the job's container | `7g` ([0044](../decisions/0044-hosted-agent-resource-limits.md)) |
| `CI_SANDBOX_ALLOWLIST` | Allowlist file mounted into the proxy | `./network/allowlist.txt` (override is for tests; **Open: compose-network**) |
| `CI_SANDBOX_PACKAGES` | `--packages` folder | unset: no `/packages` mount |
| `CI_SANDBOX_CONN_*` | Service connection hand-off (§13.3), set for a mapped job only, passed by name only | unset: no sign-in |

```bash
docker compose -p <project> run --rm sandbox
```

**Entrypoint** (`/opt/ci-sandbox/entrypoint.sh`, PID 1 runs as root, then drops to `vsts`; it takes no arguments):

1. Exits 2 with `entrypoint: no job file at /__w/_ci/job/job.json` on stderr when the job file is missing.
2. As root, copies `/__w/_ci/source` into `/__w/1/s`, owned by `vsts`, unless the job file's `checkout` is `none`, which leaves `/__w/1/s` empty ([0040](../decisions/0040-fresh-workspace-copy-per-job.md)).
3. Sources `/opt/ci-sandbox/ado-env.sh`, which exports the predefined variables below. When `CI_SANDBOX_CONN_NAME` is set, it then signs in as §13.4 says, and exits 4 if that fails.
4. Runs `python3 /opt/ci-sandbox/run-job.py /__w/_ci/job/job.json /__w/_ci/job/result.json` (§6) as `vsts` with the environment kept, and exits with its exit code. If the job runner is missing it exits 4 with `entrypoint: job runner not installed`.

Predefined variables exported by `ado-env.sh` (job-scoped ones are set by the job runner, §6):

```bash
TF_BUILD=True
AGENT_OS=Linux
AGENT_OSARCHITECTURE=X64            # ARM64 on arm64 hosts
AGENT_NAME=ci-sandbox
AGENT_TEMPDIRECTORY=/__w/_temp
AGENT_TOOLSDIRECTORY=/opt/hostedtoolcache
AGENT_WORKFOLDER=/__w
BUILD_SOURCESDIRECTORY=/__w/1/s
BUILD_REPOSITORY_LOCALPATH=/__w/1/s
BUILD_ARTIFACTSTAGINGDIRECTORY=/__w/1/a
BUILD_STAGINGDIRECTORY=/__w/1/a
BUILD_BINARIESDIRECTORY=/__w/1/b
BUILD_BUILDID=1
BUILD_REASON=Manual
SYSTEM_DEFAULTWORKINGDIRECTORY=/__w/1/s
SYSTEM_TEAMPROJECT=ci-sandbox
SYSTEM_COLLECTIONURI=https://dev.azure.invalid/   # never contacted
```

## 4. Exit codes

Used by the wrapper, the entrypoint and the runner alike. The wrapper passes the runner's code through unchanged, except for 4 and 130, which it may also raise itself.

| Code | Meaning | Anything ran? |
| --- | --- | --- |
| 0 | Result `Succeeded` or `SucceededWithIssues` (HR8) | yes |
| 1 | Result `Failed` or `Canceled`: a step or job failed, or timed out | yes |
| 2 | Usage error: bad arguments, unknown mode, input file missing or unreadable | no |
| 3 | Validation failed: not fully built, unsupported key, non-bash step (HR6), dependency error | no |
| 4 | Environment error: Docker missing, image build failed, proxy didn't start, invalid allowlist, runner missing | no |
| 130 | Interrupted (SIGINT); the proxy is still stopped | maybe |

## 5. Runner CLI and the plan JSON

```text
bin/run-pipeline.py <mode> [--var NAME=value]... [--var-file <path>]... [--connections <path>] [--plan] <file> [script args...]
```

It runs on the host, with Python 3.12+ and `pyyaml` ([0039](../decisions/0039-host-side-orchestrator.md)). Without `--plan`, the wrapper also passes `--project <project> --run-dir <run-dir> --workspace <dir>` and the `--image`, `--packages`, `--cpus` and `--memory` options of §2.

- Without `--plan`: validates, prints the plan as text (§5.3), then runs it (exit codes §4).
- With `--plan`: validates and prints the plan JSON below on stdout, then exits: 0 when `valid` is true, 3 when false. Nothing runs, and no Docker is needed. Messages for humans go to stderr.
- Usage errors print `run-pipeline: <message>` on stderr and exit 2; no JSON is printed.

### 5.1 Schema

```json
{
  "schemaVersion": 1,
  "mode": "pipeline | steps | script",
  "source": "/home/me/repo/build/pipeline.full.yml",
  "valid": true,
  "errors": [
    {
      "code": "not-fully-built | unsupported-key | non-bash-step | unsupported-checkout | variable-group | container-job | services | unknown-dependency | dependency-cycle | duplicate-name | yaml-error | empty | connections-file | unknown-job | unknown-connection",
      "message": "human-readable, names the key or step",
      "path": "stages[0].jobs[1].steps[2]",
      "stage": "Build", "job": "Compile", "step": 2, "displayName": "Publish", "key": "task"
    }
  ],
  "warnings": [
    {
      "code": "ado-only-key", "key": "pool", "path": "stages[0].jobs[1].pool",
      "message": "'pool' at stages[0].jobs[1].pool is accepted but has no effect here: it only says where or when ADO runs the pipeline"
    }
  ],
  "variables": { "Configuration": "Release" },
  "stages": [
    {
      "id": "Build", "displayName": "Build", "dependsOn": [], "condition": "succeeded()",
      "variables": {},
      "jobs": [
        {
          "id": "Build.Test_linux", "name": "Test", "stage": "Build", "displayName": "Test linux",
          "kind": "job | deployment", "environment": null,
          "matrixEntry": "linux", "parallelIndex": null,
          "dependsOn": ["Build.Compile"], "condition": "succeeded()",
          "variables": { "os": "linux" },
          "timeoutInMinutes": 60, "continueOnError": false,
          "connection": null,
          "steps": [
            { "index": 0, "kind": "checkout", "repository": "self", "displayName": "Checkout self" },
            {
              "index": 1, "kind": "bash", "name": "hello", "displayName": "Say hello",
              "script": "echo hello", "filePath": null, "arguments": [],
              "env": {}, "workingDirectory": null, "condition": "succeeded()",
              "continueOnError": false, "enabled": true, "timeoutInMinutes": 0
            }
          ]
        }
      ]
    }
  ]
}
```

Rules:

- `errors` lists **every** problem found, not the first; `valid` is true exactly when `errors` is empty. When `valid` is false, `stages` may be empty.
- `stages` is in run order: sorted by `dependsOn`, ties kept in document order. `jobs` is in run order within each stage, the same way.
- `steps` and `script` modes produce one stage `__default` with one job `Job` (id `__default.Job`). In `script` mode the job has one `bash` step with `filePath` set to the script, `arguments` set, and `script` null.
- A `script:` step is planned as `"kind": "bash"`. Omitted properties get ADO defaults: `condition` `succeeded()`, `enabled` true, `continueOnError` false, `timeoutInMinutes` 0 (none) for steps and 60 for jobs.
- A matrix job becomes one job per entry: `id` `<stage>.<job>_<entry>`, `matrixEntry` set, entry variables merged into `variables`. `parallel: n` becomes n jobs: `id` `<stage>.<job>_<i>`, `parallelIndex` 1..n. Other jobs' `dependsOn` on the original name expands to all of its copies.
- A `deployment:` job with `strategy.runOnce` becomes `"kind": "deployment"`, with `environment` recorded and the steps of `preDeploy`, `deploy`, `routeTraffic`, `postRouteTraffic` then `on.success`/`on.failure` hooks flattened in that order (hooks keep their own `condition`).
- Nothing is ignored silently ([0059](../decisions/0059-ado-placement-keys-accepted-with-warning.md)). `warnings` lists, in document order, one `ado-only-key` entry for each occurrence of a key that only says where or when ADO runs the pipeline, with its path: at pipeline level `trigger`, `pr`, `schedules`, `pool`, `resources.pipelines` and `lockBehavior`; at job level (`job:` and `deployment:`) `pool`, `workspace`, `uses`, `templateContext` and `cancelTimeoutInMinutes`. These keys are accepted and have no effect. Any other key that isn't supported is an `unsupported-key` error. Warnings don't affect `valid` or the exit code. With `--plan`, each warning is also printed on stderr as `run-pipeline: warning: <message>`.
- `connection` is the job's service connection name from the `--connections` mapping file, matched as §13.2 says, or `null` when the job has none or no mapping file was given.

### 5.2 Error codes

| Code | Raised for |
| --- | --- |
| `not-fully-built` | `template:`, `extends:`, or `${{` anywhere |
| `unsupported-key` | a key that is neither supported nor one of the ADO-only keys in `warnings` (§5.1) |
| `non-bash-step` | `task:`, `publish:`, `download:`, `getPackage:`, `pwsh:`, `powershell:`, `template:` steps (HR6) |
| `unsupported-checkout` | `checkout:` other than `self` or `none` |
| `variable-group` | `variables: - group:` with no `--var`/`--var-file` value for it |
| `container-job`, `services` | a job with `container:` or `services:` |
| `unknown-dependency`, `dependency-cycle`, `duplicate-name` | bad `dependsOn` graphs and repeated stage or job names |
| `yaml-error`, `empty` | unparsable YAML; a document with nothing to run |
| `connections-file`, `unknown-job`, `unknown-connection` | a bad line in the `--connections` mapping file, a key that matches no planned job, a connection with no file (§13.2) |

### 5.3 Text plan and summary

Before running, the runner prints the plan, then streams step output, then prints the summary:

```text
==> Plan (pipeline: pipeline.full.yml)
  [warning] 'trigger' at trigger is accepted but has no effect here: it only says where or when ADO runs the pipeline
  [warning] 'pool' at stages[0].jobs[1].pool is accepted but has no effect here: it only says where or when ADO runs the pipeline
  Stage Build
    Job Compile             3 steps
    Job Test_linux          2 steps  (matrix: linux)
==> Stage Build / Job Compile / Step 1: Checkout self
...
==> Summary
  Stage   Job          Result                Duration
  Build   Compile      Succeeded             00:00:04
  Build   Test_linux   Failed                00:00:01
  Result: Failed
```

`<run-dir>/_ci/summary.json` holds the same data:

```json
{ "result": "Failed", "exitCode": 1,
  "jobs": [{ "id": "Build.Compile", "result": "Succeeded", "durationSeconds": 4.1 }] }
```

## 6. Job file and job result

The contract between the pipeline loop (pipeline-mode, on the host) and the job runner (runner-exec, in the job's container). The pipeline loop writes the job file into `<run-dir>/_ci/jobs/<job id>/`, mounted at `/__w/_ci/job`; `run-job.py` runs it and writes the result next to it.

```text
run-job.py <job.json> <result.json>
```

Job file: one job object from §5.1, plus:

```json
{
  "job": { "...": "one element of stages[].jobs[] from §5.1" },
  "checkout": "self | none",
  "variables": { "Configuration": "Release", "Build.Compile.stepName.out": "x" },
  "secrets": ["Token"],
  "directories": { "sources": "/__w/1/s", "artifacts": "/__w/1/a", "binaries": "/__w/1/b", "temp": "/__w/_temp" },
  "dependencies": { "Compile": { "result": "Succeeded", "outputs": { "setvars.version": "1.2.3" } } }
}
```

- `variables` is already resolved in order: predefined, pipeline, stage, job, `--var`/`--var-file`, dependency outputs. Steps' `##vso[task.setvariable]` add to it as the job runs.
- `directories` lets tests run jobs outside the container with temporary folders.

Result file:

```json
{
  "id": "Build.Compile",
  "result": "Succeeded | SucceededWithIssues | Failed | Canceled | Skipped",
  "durationSeconds": 4.1,
  "steps": [{ "index": 1, "displayName": "Say hello", "result": "Succeeded", "exitCode": 0, "durationSeconds": 0.2 }],
  "outputs": { "setvars.version": "1.2.3" },
  "issues": [{ "type": "warning | error", "message": "...", "step": 1 }]
}
```

`run-job.py` exits 0 when `result` is `Succeeded`, `SucceededWithIssues` or `Skipped`, 1 otherwise, and 2 for an unreadable job file. Output variable keys are `<step name>.<variable>`, as ADO's `dependencies.<job>.outputs['<step>.<var>']`.

## 7. Compose project and networks

```yaml
name: ci-sandbox
services:
  proxy:
    image: ci-sandbox-proxy
    build: ./proxy
    networks: [sandbox-internal, egress]
    volumes:
      - ${CI_SANDBOX_ALLOWLIST:-./network/allowlist.txt}:/etc/squid/allowlist.txt:ro
      - ${CI_SANDBOX_RUN_DIR}/proxy:/var/log/ci-sandbox
    healthcheck: { test: ["CMD", "/usr/local/bin/proxy-health"] }
  sandbox:
    image: ${CI_SANDBOX_IMAGE:-ci-sandbox}
    build: .
    networks: [sandbox-internal]
    depends_on: { proxy: { condition: service_healthy } }
    cap_drop: [NET_ADMIN, NET_RAW]
    cpus: ${CI_SANDBOX_CPUS:-2}
    mem_limit: ${CI_SANDBOX_MEMORY:-7g}
    volumes:
      - ${CI_SANDBOX_WORKSPACE}:/__w/_ci/source:ro
      - ${CI_SANDBOX_JOB_DIR}:/__w/_ci/job
      - ${CI_SANDBOX_ARTIFACTS_DIR}:/__w/1/a
networks:
  sandbox-internal: { internal: true }
  egress: {}
```

`name: ci-sandbox` is the default; each run overrides it with `-p <project>` (§1). Invariants (architecture §7, HR3, HR7): the sandbox is on `sandbox-internal` only; no `privileged`, no added capabilities, no Docker socket, no `network_mode`; the workspace is mounted only read-only, and never at `/__w/1/s` (checked by `scripts/check-conventions.sh`). Only the proxy is on `egress`.

## 8. Allowlist file

`network/allowlist.txt` ([docs/network.md](../network.md)), read by the proxy at start:

```text
# comment lines start with #; blank lines are ignored
# one entry per line; surrounding whitespace is trimmed
# exactly example.com
example.com
# github.com and every subdomain
.github.com
```

Each line is trimmed, then, unless it is empty or a `#...` comment, **normalized before the grammar check** ([0058](../decisions/0058-allowlist-entries-follow-fqdn-conventions.md)), following FQDN conventions:

1. Lowercased, because DNS names are case-insensitive (RFC 4343): `Example.COM` is `example.com`.
2. One trailing dot stripped: `example.com.` is `example.com`, `.Example.com.` is `.example.com`.

Grammar, per normalized entry: `^\.?([a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]{2,63}$`, at most 253 characters without the leading dot. Anything else is refused: IPs, CIDRs, `*`, URLs, ports, paths, an empty label (`example.com..`, `a..b.com`), and a comment after an entry on the same line (`example.com # why`; put the reason on a `#` line above). Messages quote the line as written. A refused file stops the proxy before Squid starts, with exit 4 and one stderr line per bad entry:

```text
allowlist: line 7: '10.0.0.1' is not allowed (IP addresses are not allowed)
allowlist: line 9: '*.example.com' is not allowed (use .example.com for subdomains)
allowlist: line 11: 'example.com..' is not allowed (empty label)
allowlist: line 12: 'example.com # why' is not allowed (comments go on their own line)
```

An empty file, or one with only comments, is valid and means fully offline (HR2).

## 9. Proxy log and blocked-host report

The proxy writes one line per request to `/var/log/ci-sandbox/access.log` (`<run-dir>/proxy/access.log` on the host), with this Squid `logformat`:

```text
logformat cisandbox %ts.%03tu %>a %Ss/%>Hs %rm %>rd %>rP %ssl::>sni
1764950400.123 172.20.0.3 TCP_DENIED/403 CONNECT registry.npmjs.org 443 -
1764950401.456 172.20.0.3 TCP_TUNNEL/200 CONNECT github.com 443 github.com
```

Fields: time, client, status/HTTP code, method, host, port, SNI (`-` when none). A request is **blocked** when its status starts with `TCP_DENIED` or the HTTP code is 403.

`docker compose exec -T proxy /usr/local/bin/blocked-report` prints the report on stdout, one line per blocked host, most requests first, then by name:

```text
Blocked: registry.npmjs.org (3 requests)
Blocked: pypi.org (1 request)
```

It prints nothing when nothing was blocked, and always exits 0. The wrapper prints it after the run output, on stderr, and also saves it as `<run-dir>/blocked.txt`. Hosts are never added to the allowlist automatically.

## 10. Run folder and logs

One folder per run, `<run-dir>` = `runs/<repo>/<n>/` in the ci-sandbox checkout, git-ignored ([0053](../decisions/0053-run-folders-grouped-by-repository.md)). `<repo>` is `--repo <name>`, or else the name of the workspace's git repository, made safe for a folder name; `<n>` is that repository's highest number plus one. The wrapper prints the folder at the start and in the summary. Nothing is deleted automatically; `run-sandbox clean` (§2) deletes run folders on request, including files a job wrote as `vsts` (UID 1001). Its layout:

```text
<run-dir>/
├── run.json          written by the wrapper: mode, input, workspace, image, project, start/end times, exitCode
├── output.log        everything the run printed (stdout and stderr, in order)
├── blocked.txt       the blocked-host report (§9); empty when nothing was blocked
├── proxy/
│   └── access.log    §9
├── _ci/
│   ├── plan.json     §5.1
│   ├── summary.json  §5.3
│   └── jobs/<job id>/job.json, result.json   §6; mounted at that job's /__w/_ci/job
└── <job id>/         one per job, named after its stage and job; mounted at that job's /__w/1/a
```

```json
{ "mode": "pipeline", "input": "/home/me/repo/build/pipeline.full.yml", "workspace": "/home/me/repo",
  "image": "ci-sandbox", "project": "ci-sandbox", "startedAt": "2026-12-05T10:00:00Z",
  "endedAt": "2026-12-05T10:01:00Z", "exitCode": 0 }
```

## 11. Build args and the toolchain hook

The `Dockerfile` (sandbox-image) declares these args and runs the optional-tools hook (toolchain-args) between the base layer and the sandbox scripts:

| Arg | Default | Effect |
| --- | --- | --- |
| `INSTALL_PWSH` | `false` | PowerShell 7 |
| `INSTALL_AZCLI` | `false` | Azure CLI |
| `INSTALL_NODE` | `false` | Node.js, major `NODE_VERSION` (**Open: toolchain-args**) |
| `INSTALL_DOTNET` | `false` | .NET SDK `DOTNET_VERSION` (**Open: toolchain-args**) |
| `EXTRA_APT_PACKAGES` | empty | space-separated apt packages |
| `TARGETARCH` | set by Docker | `amd64` or `arm64` |

```dockerfile
COPY sandbox/toolchain/ /tmp/toolchain/
RUN if [ -f /tmp/toolchain/install-optional.sh ]; then \
      INSTALL_PWSH="$INSTALL_PWSH" INSTALL_AZCLI="$INSTALL_AZCLI" INSTALL_NODE="$INSTALL_NODE" \
      NODE_VERSION="$NODE_VERSION" INSTALL_DOTNET="$INSTALL_DOTNET" DOTNET_VERSION="$DOTNET_VERSION" \
      EXTRA_APT_PACKAGES="$EXTRA_APT_PACKAGES" TARGETARCH="$TARGETARCH" \
      bash /tmp/toolchain/install-optional.sh; fi \
 && rm -rf /tmp/toolchain /var/lib/apt/lists/*
```

`install-optional.sh` exits non-zero, naming the arg, when a value isn't `true` or `false`, or when a tool has no build for `TARGETARCH`: `toolchain: INSTALL_PWSH has no arm64 build`.

## 12. Fixture format

Each acceptance pipeline is a pair:

```text
examples/pipelines/<name>.full.yml          the fully built YAML, secrets removed
tests/fixtures/pipelines/<name>.expected.json
```

```json
{
  "input": "examples/pipelines/<name>.full.yml",
  "mode": "pipeline",
  "args": ["--var", "Token=dummy"],
  "exitCode": 1,
  "result": "Failed",
  "jobs": [{ "id": "Build.Compile", "result": "Succeeded" }, { "id": "Build.Test", "result": "Failed" }],
  "errorCodes": [],
  "outputContains": ["==> Summary"],
  "blocked": []
}
```

A rejected pipeline has `"exitCode": 3`, `"jobs": []` and the expected `errorCodes`. `blocked` lists hosts expected in the blocked-host report. An optional `"requires": ["connection"]` marks a pipeline that needs real credentials: its end-to-end test runs only behind `require_connection` (§13), and its `args` name no values, which the test supplies.

**Where expected results come from** ([0061](../decisions/0061-acceptance-pipelines-and-expected-results.md)): for a real pipeline, recorded from a real ADO run of the same pipeline; for a synthetic one (`synthetic-*`), written by hand, because it can't run in ADO the same way.

**Steps call script files** ([0057](../decisions/0057-bash-steps-call-script-files.md)): in every pipeline and step list under `examples/` and `tests/fixtures/`, each `bash:` and `script:` body is one line, a call to a script file that exists in the repository, given relative to the repository root (or after `$(Build.SourcesDirectory)/` or `$(System.DefaultWorkingDirectory)/`), optionally followed by arguments. No logic is inline: no newline, `;`, `&`, `|`, `<`, `>`, backquote or `$(` other than an ADO macro `$(Name)`. A file exempt because it tests rejection or unexpanded input says so with a `# conventions: inline-bash (<reason>)` line. `scripts/check-conventions.sh` enforces it.

## 13. Service connections

Proposed ([0056](../decisions/0056-local-service-connections-for-az.md)); built by the service-connections spec, with the mapping file matched by runner-plan and the per-job hand-off made by pipeline-mode. A local stand-in for an ADO service connection, so `az` in a `bash:` step runs signed in. Azure only: a connection is always an Azure service principal. No task is run or emulated (HR6).

### 13.1 Connection file

One file per connection, on the host, outside the repository: `$CI_SANDBOX_CONNECTIONS_DIR/<name>.env`, default `~/.ci-sandbox/connections/<name>.env`. `<name>` is any name the user chooses, and matches `^[A-Za-z0-9][A-Za-z0-9._ -]*$`. The only credential source is a service principal in this file: the user's own `az login` and token cache are never read, mounted or reused.

```text
# lines starting with # are comments; blank lines are ignored
# one KEY=value per line, split at the first =; no quoting, no expansion
TENANT_ID=00000000-0000-0000-0000-000000000000
CLIENT_ID=00000000-0000-0000-0000-000000000000
CLIENT_SECRET=...
SUBSCRIPTION_ID=00000000-0000-0000-0000-000000000000
```

`TENANT_ID`, `CLIENT_ID` and `SUBSCRIPTION_ID` are required. Exactly one of `CLIENT_SECRET` and `CERTIFICATE_PATH` (an absolute host path to a PEM file holding the certificate and its private key) is set. Any other key is an error; there is no `TYPE` key.

### 13.2 Mapping file

The mapping file is the only link between a job and a connection. A pipeline's `azureSubscription:` values sit in `task:` inputs, and every task is rejected before anything runs (HR6), so the runner has nothing in the pipeline to match a connection against.

`run-sandbox --connections <file>` names the mapping file; the wrapper passes it to the runner as an absolute host path (§5). The format is the connection file's:

```text
# lines starting with # are comments; blank lines are ignored
# one <job id>=<connection name> per line, split at the first =; no quoting, no expansion
Deploy.Dev=dev-subscription
Deploy.Prod=prod-subscription
# every matrix or parallel copy of Build.Test ...
Build.Test=dev-subscription
# ... except this one, which this line names exactly
Build.Test_mac=mac-subscription
```

- **Keys are job ids** as the plan JSON gives them (§5.1) and `--plan` prints them: `<stage>.<job>`, and `__default.Job` in `steps` and `script` modes. They are matched exactly and case-sensitively.
- **Matrix and parallel copies.** A key naming a job that runner-plan expanded (`<stage>.<job>`) applies to every copy (`<stage>.<job>_<entry>`, `<stage>.<job>_<i>`), the way `dependsOn` on the original name does. A key naming one copy applies to that copy only, and wins over the original-name key. A `deployment` job is matched by its id like any other job.
- **Values** are connection names (§13.1), without `.env`. Several jobs may name the same connection; a job has at most one.
- **A job with no mapping** gets no connection: no sign-in, no `CI_SANDBOX_CONN_*` variable reaches its container, and its steps see none of the step variables of §13.4. Without `--connections`, no job has one.
- **Errors are found before anything runs.** runner-plan adds them to the plan's `errors` (§5.2), all of them, and exits 3: `connections-file` for a line with no `=`, an empty key or value, a value that isn't a valid connection name, or a key given twice; `unknown-job` for a key that matches no planned job, listing the planned job ids; `unknown-connection` for a value with no `<name>.env` in the connections folder, listing the connections there. A mapping file that is missing or unreadable is a usage error, exit 2. A connection file that exists but is invalid, or whose sign-in hosts aren't allowlisted, fails `bin/connections.py check` before the first job starts, exit 4 (§13.3).

With `--connections`, each planned job's `connection` field (§5.1) holds its connection name, or `null`.

### 13.3 Hand-off to each job's container

Sign-in happens per job, in the job's fresh container ([0038](../decisions/0038-fresh-container-per-job.md)). The pipeline loop (pipeline-mode, on the host):

1. before the first job, runs `bin/connections.py check <name>...` once, with every distinct connection the plan names; on any problem the run exits 4 and no job starts;
2. for each job, removes every `CI_SANDBOX_CONN_*` variable from the environment it gives that job's `docker compose run`, including any it inherited;
3. for a job whose `connection` is set, runs `bin/connections.py export <name>` and adds these variables to that job's `docker compose run` environment only, never to a command line:

| Variable | Value |
| --- | --- |
| `CI_SANDBOX_CONN_NAME` | `<name>` |
| `CI_SANDBOX_CONN_TENANT_ID` | `TENANT_ID` |
| `CI_SANDBOX_CONN_CLIENT_ID` | `CLIENT_ID` |
| `CI_SANDBOX_CONN_CLIENT_SECRET` | `CLIENT_SECRET`, or unset |
| `CI_SANDBOX_CONN_CERT_PEM` | the PEM content of `CERTIFICATE_PATH`, or unset |
| `CI_SANDBOX_CONN_SUBSCRIPTION_ID` | `SUBSCRIPTION_ID` |

`compose.yaml` passes each of them to the `sandbox` service by name only (`environment: [CI_SANDBOX_CONN_NAME, ...]`), and to no other service. They are never written to `job.json`, `run.json`, `output.log` or any other file in the run folder; `job.json` holds the connection's name only, in the job's `connection` field.

### 13.4 In the container

When `CI_SANDBOX_CONN_NAME` is set, the entry point, after copying the workspace and before the job runner:

1. sources `/opt/ci-sandbox/connections/env.sh`, which exports the step variables below and unsets every `CI_SANDBOX_CONN_*` variable except those `login.sh` needs, which it passes on;
2. runs `/opt/ci-sandbox/connections/login.sh` as `vsts`: `az login --service-principal` with the client secret, or with the certificate written to a file under `/dev/shm` (mode 0600, owned by `vsts`), then `az account set --subscription`. A failure exits 4 and no step runs.

When it is unset, neither runs, and no step variable below is set.

Step variables, as `AzureCLI@2` sets them with `addSpnToEnvironment: true`, plus the subscription:

| Variable | Value |
| --- | --- |
| `servicePrincipalId` | client ID |
| `servicePrincipalKey` | client secret (unset with a certificate) |
| `servicePrincipalCertificatePath` | the `/dev/shm` certificate file (unset with a secret) |
| `tenantId` | tenant ID |
| `subscriptionId` | subscription ID |

The `az` token cache is in `vsts`'s home in the job's container, and is discarded with it; the next job signs in again, as its own connection or not at all.

### 13.5 Masking

`run-job.py` (runner-exec) masks, as `***`, every occurrence in step output of the value of each of these variables that is set and non-empty: `servicePrincipalKey`, `CI_SANDBOX_CONN_CLIENT_SECRET`, `CI_SANDBOX_CONN_CERT_PEM`, and each line of the certificate's PEM body. Masking uses the values in the job runner's environment; the values are never written to `job.json` (§6), whose `secrets` list holds job variable names only.
