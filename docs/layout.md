# Expected repository layout

**Status:** Binding (decision 0028), moved out of `AGENTS.md`. Parts of it aren't built yet.
**Last updated:** 2026-12-13

The repository started empty. Build toward this structure, and keep this file updated when the structure changes. If it ever disagrees with [AGENTS.md](../AGENTS.md), `AGENTS.md` wins.

```text
.
├── AGENTS.md                 # Source of truth and index, under 100 lines (decision 0028)
├── CLAUDE.md                 # Imports AGENTS.md for Claude Code
├── agent-sessions/           # One file per session: YYYY/MM/<UTC time>--<branch>--<session id>.md; README.md has the format (0033)
├── README.md                 # User-facing quick start
├── .gitattributes            # LF line endings
├── .claude/
│   ├── settings.json         # Hook configuration: runs the scripts in .claude/hooks/
│   ├── hooks/                # Hook scripts (0027): docs-hook.sh, tests-hook.sh, failure-hook.sh, context-hook.sh
│   └── skills/
│       ├── update-docs/SKILL.md          # How docs are updated (AGENTS.md → docs/)
│       ├── test-first/SKILL.md           # Write the failing test, then the artifact
│       ├── customize-toolchain/SKILL.md  # Dockerfile toolchain and runtime installs
│       └── verify-change/SKILL.md        # Definition of done
├── scripts/
│   ├── check-docs.sh         # Enforces the docs rules
│   ├── check-tests.sh        # Refuses artifacts that no test covers
│   ├── check-guards.sh       # Fails if hooks, artifact list or enforcement files are missing
│   ├── check-red.sh          # Proves each test fails without its artifacts
│   ├── check-specs.sh        # Checks docs/specs: template, table, ownership, dependencies (0054)
│   ├── session.sh            # Session files: new, recent, check, head (0033)
│   ├── gen-registries.sh     # Writes the generated decision index, §9 summary and spec table (0055)
│   ├── doctor.sh             # Reports which tools are available
│   └── docs-stale-terms.txt  # Renamed or removed terms that must not return
├── docs/
│   ├── issues/               # One file per known issue (<slug>.md); closed by deleting it (0033)
│   ├── awaiting/             # One file per question for the repository owner (<slug>.md) (0033)
│   ├── architecture.md       # Design and decisions summary
│   ├── network.md            # Network allowlist rules
│   ├── layout.md             # This file
│   ├── specs/                # Build specs: README.md (task table), interfaces.md, one <name>.md per component (0054)
│   └── decisions/            # Decision records (NNNN-slug.md): Proposed drafts, append-only once decided
├── Dockerfile                # Sandbox image; toolchain is customized here
├── compose.yaml              # sandbox (one container per job) + proxy services, internal + egress networks
├── network/
│   └── allowlist.txt         # Outbound allowlist (source of truth)
├── proxy/
│   ├── Dockerfile            # Ubuntu LTS + Squid with TLS support (squid-openssl)
│   └── squid.conf            # Reads allowlist.txt; checks CONNECT host and SNI; denies everything else
├── sandbox/                  # Runs inside each job's container
│   ├── entrypoint.sh         # Copies the read-only workspace to /__w/1/s, switches to vsts, starts run-job.py
│   ├── run-job.py            # Runs one job's steps; writes its result and output variables
│   ├── ado-env.sh            # Sets ADO predefined variables
│   └── connections/          # Service connection sign-in before the first step (0056)
├── bin/                      # Runs on the host
│   ├── run-sandbox           # Host wrapper (bash): builds, starts and stops the proxy, calls run-pipeline.py
│   ├── run-sandbox.ps1       # Host wrapper for Windows/PowerShell
│   ├── run-pipeline.py       # Validates and plans; runs each job in a fresh container; reports
│   └── connections.py        # Checks and exports the host-side service connections a --connections mapping names (0056)
├── runs/                     # Git-ignored run results: runs/<repo>/<n>/<stage.job>/ is each job's /__w/1/a (0053)
├── examples/
│   ├── hello.sh
│   ├── steps.yml
│   └── pipelines/            # Real and synthetic fully built pipelines (secrets removed); acceptance tests
│       └── scripts/          # The scripts their bash steps call; no inline bash in examples or fixtures (0057)
├── package.json              # pnpm devDependencies (Biome from npm; bats and its libraries from GitHub tags); packageManager pins pnpm
├── pnpm-lock.yaml            # Pins the exact versions and commits (node_modules/ is git-ignored)
├── biome.json                # Biome lint and format settings (decision 0030); excludes examples/pipelines/ and tests/fixtures/ (0062)
└── tests/                    # bats-core tests, written BEFORE their artifacts (Test first)
    ├── run-all.sh            # Runs every *-test.bats (--fast skips docker-tagged tests)
    ├── helpers/              # common.bash (libraries, require_docker, make_repo), docs.bash, connections.bash (require_connection)
    ├── artifact-paths.txt    # Which paths are artifacts and need a covering test
    ├── *-test.bats           # Tooling: check-tests, check-docs, docs-hook, failure-hook,
    │                         #   context-hook, guards, check-red, doctor
    ├── network-test.bats     # Allowlisted host reachable; everything else blocked
    ├── sudo-test.bats        # Non-root user with working passwordless sudo
    ├── runner-test.bats      # bin/run-pipeline.py through its CLI, including --plan
    ├── pipeline-test.bats    # Examples and pipelines end to end; exit codes and output
    └── fixtures/             # Test inputs: offline .deb, pipelines with expected results
```
