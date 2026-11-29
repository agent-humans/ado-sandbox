# ci-sandbox

Run Azure DevOps (ADO) pipelines locally, in a Docker sandbox that can only reach the hosts you allow.

> **Status: planning.** The design and the tooling around it are done, but the sandbox itself (`Dockerfile`, proxy, `run-sandbox`) isn't built yet. The commands below show how it will work once it is. Progress is tracked in [docs/progress.md](docs/progress.md).

## Why

Pipeline steps are usually tested by pushing a commit and waiting for CI. That's slow, and it hides problems until late:

- **Hidden network dependencies.** A step quietly downloads a tool or calls a service that the pipeline never declared.
- **Agent differences.** A script works on your machine but not on a hosted agent.

ci-sandbox runs your pipeline in a container that looks like a hosted ADO Linux agent. It is offline by default. Anything the pipeline tries to reach that isn't on the allowlist is blocked and reported.

## What it does

- Runs a **fully built ADO pipeline** (templates already expanded by ADO) end to end: stages, jobs, `dependsOn`, conditions, variables, output variables and matrix jobs.
- Also runs a bare list of steps, or a single bash script.
- Runs **bash steps only** (`bash:`, `script:`, `checkout: self`). Every `task:` step is rejected before anything runs.
- Runs steps as a non-root user with **passwordless `sudo`**, as hosted agents do. Each job runs in a **fresh container** with its own copy of your workspace, limited to 2 CPUs and 7 GB by default. Your checkout is never changed; each job's `$(Build.ArtifactStagingDirectory)` is kept in this repository, in `runs/<repo>/<n>/` (named after your repository, or `--repo <name>`, and numbered per run), until you delete it. Runs started at the same time don't interfere.
- Allows **outbound traffic only to the hosts** in [`network/allowlist.txt`](network/allowlist.txt). The network enforces this, not proxy settings: the sandbox has no route out, except through an allowlisting proxy.
- Propagates exit codes. A failing step fails the run.

It does not connect to Azure DevOps or register an agent.

## Planned usage

Get the fully built YAML from ADO yourself: use "Download full YAML" in the pipeline editor, or a preview run through the REST API, which returns `finalYaml`. ci-sandbox never contacts Azure DevOps.

```bash
# A fully built pipeline (download it from ADO with templates expanded)
bin/run-sandbox pipeline ./pipeline.full.yml

# A list of steps
bin/run-sandbox steps ./steps.yml

# A bash script, with arguments
bin/run-sandbox script ./build.sh --release
```

On Windows, `bin/run-sandbox.ps1` takes the same arguments.

When a run finishes, the blocked hosts are listed, for example `Blocked: registry.npmjs.org (3 requests)`. To allow a host, add it to `network/allowlist.txt` with a comment saying why. The list ships empty.

## Customizing the toolchain

The toolchain is defined in the `Dockerfile`. Optional tools are behind build args, and all are off by default:

| Build arg | Installs |
| --- | --- |
| `INSTALL_PWSH` | PowerShell 7 (`pwsh`) |
| `INSTALL_AZCLI` | Azure CLI |
| `INSTALL_NODE` | Node.js LTS (`NODE_VERSION` picks the major version) |
| `INSTALL_DOTNET` | .NET SDK (`DOTNET_VERSION` picks the version) |
| `EXTRA_APT_PACKAGES` | A space-separated list of extra apt packages |

Add your own tools in the marked section at the end of the `Dockerfile`, or build a derived image (`FROM ci-sandbox`) and run it with `--image <name>`. Details: [the customize-toolchain skill](.claude/skills/customize-toolchain/SKILL.md).

## Requirements

- Docker with Docker Compose, on an amd64 or arm64 host
- Bash: Git Bash, WSL, Linux or macOS. Or PowerShell 5.1+ on Windows.
- Python 3.12+ with pyyaml: the runner runs on the host.
- For the test suite and linting: Bash 4+, and Node.js with pnpm 10+ (then run `pnpm install --frozen-lockfile`). Check your machine with `bash scripts/doctor.sh`.

## Contributing

Start with [AGENTS.md](AGENTS.md). It holds the rules for this repository and links everything else. It applies to humans as well as AI agents.

- **Test first.** Every behavior gets a failing [bats](https://github.com/bats-core/bats-core) test before the code that makes it pass. Run the suite with `tests/run-all.sh`.
- **Checks.** Run `scripts/check-docs.sh`, `scripts/check-tests.sh --all`, `scripts/check-guards.sh` and `pnpm lint` (Biome) before committing.
- **Decisions** are recorded in [docs/decisions/](docs/decisions/README.md). The design is in [docs/architecture.md](docs/architecture.md).

## License

[MIT](LICENSE)
