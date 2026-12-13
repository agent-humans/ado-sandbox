# Host wrapper (PowerShell)

Status: Draft   Wave: 3   Depends on: host-wrapper, interfaces §2, interfaces §3, interfaces §4, interfaces §9, interfaces §10

## Goal

Build `bin/run-sandbox.ps1`, which behaves exactly like `bin/run-sandbox` from PowerShell 5.1 and later on Windows: same arguments, same Compose calls, same output, same exit codes. This is the PowerShell half of architecture §11 step 5.

## Scope

In:

- `bin/run-sandbox.ps1`, with the same behavior as host-wrapper's acceptance list.
- Parity tests that run both wrappers against host-wrapper's fake `docker` and compare the recorded calls, the output and the exit codes.

Out: the Bash wrapper and the fake `docker` (host-wrapper); end-to-end runs (pipeline-mode).

## Owns

- `bin/run-sandbox.ps1`
- `tests/wrapper-ps1-test.bats`
- `tests/fixtures/wrapper-ps1/**`

## Interface

- CLI, project, Compose and runner calls, exit codes, report and run folder: interfaces §1, §2, §4, §5, §9 and §10, exactly as for `bin/run-sandbox`.
- Built after the Windows path spike ([0047](../decisions/0047-windows-path-spike.md)); its findings, in architecture §4.4, may change acceptance 1 and stress case 1.
- Tests call `powershell.exe -NoProfile -ExecutionPolicy Bypass -File bin/run-sandbox.ps1 ...` and skip with `require_windows` elsewhere.

## Acceptance

1. For each host-wrapper acceptance case that involves arguments, Compose calls, runner calls or exit codes, including `run-sandbox clean` (host-wrapper acceptance 23 to 28), the PowerShell wrapper records the same `docker` calls and runner arguments as the Bash wrapper (paths compared after normalizing to Windows form).
2. HR8: the PowerShell wrapper exits with the runner's exit code: 0, 1, 2, 3, 4 and 130 pass through.
3. HR5: `pipeline`, `steps` and `script` with arguments reach the runner unchanged.
4. `-h` and `--help` print the same usage as the Bash wrapper.
5. The blocked-host report is printed on stderr and saved to `blocked.txt`, as in the Bash wrapper.
6. The run's project (proxy and networks) is removed after a failed run and after Ctrl-C ([0037](../decisions/0037-proxy-per-run.md)).
7. The script runs on Windows PowerShell 5.1 (no PowerShell 7-only syntax), checked by running it with `powershell.exe`.
8. The script has CRLF-safe parsing: `.gitattributes` doesn't force LF on it, and it runs either way.

## Stress cases

1. Paths with spaces, drive letters and UNC paths reach Docker in a form it accepts.
2. A `--var` value with `"`, `$` or backticks reaches the runner unchanged (PowerShell quoting).
3. Running from a folder whose path contains non-ASCII characters works.
4. `$ErrorActionPreference = 'Stop'` doesn't turn Docker's stderr output into a terminating error.
5. An execution policy of `Restricted` gives a clear message rather than a silent failure when run by name.

## Decisions

- [0009](../decisions/0009-docker-compose-orchestration.md)
- [0010](../decisions/0010-project-name-ci-sandbox.md)
- [0037](../decisions/0037-proxy-per-run.md)
- [0047](../decisions/0047-windows-path-spike.md)
- [0052](../decisions/0052-own-compose-project-per-concurrent-run.md)
- [0060](../decisions/0060-fixed-vsts-uid-and-run-folder-cleanup.md)

## Open

1. **Testing off Windows.** Only `require_docker`, `require_windows` and `require_connection` (real Azure sign-ins only) may skip tests. Should `pwsh` on macOS and Linux run these tests too (a new `require_pwsh` skip), or are they Windows-only?
2. **PowerShell 7.** Must the script also run under `pwsh` 7 on Windows, or is 5.1 the only target?
