# Build specs

**Status:** Draft. Contracts for planned work; nothing they describe is built yet.
**Last updated:** 2026-12-13

One spec per buildable component, written as a contract for an agent task ([0054](../decisions/0054-build-specs-in-docs-specs.md), Proposed). The table below is the task list: each row becomes one task, `Depends on` gives the edges, and `Wave` groups tasks that can run in parallel. Shared contracts are in [interfaces.md](interfaces.md). `AGENTS.md` and the docs it links win over any spec; a spec that disagrees with them is wrong.

## Specs

| Spec | Status | Wave | Depends on | Owns |
| --- | --- | --- | --- | --- |
| shared-files | Ready | 0 | - | `agent-sessions/**`, `scripts/session.sh`, `tests/session-test.bats`, `docs/issues/**`, `docs/awaiting/**`, `docs/progress.md`, `docs/session-log.md`, `docs/failures.md`, `docs/decisions/README.md`, `docs/specs/README.md`, `scripts/gen-registries.sh`, `tests/gen-registries-test.bats`, `scripts/check-specs.sh`, `tests/check-specs-test.bats`, `scripts/check-docs.sh`, `tests/check-docs-test.bats`, `tests/helpers/docs.bash`, `scripts/check-guards.sh`, `tests/guards-test.bats`, `scripts/docs-stale-terms.txt`, `.claude/settings.json`, `.claude/hooks/failure-hook.sh`, `tests/failure-hook-test.bats`, `.claude/hooks/docs-hook.sh`, `tests/docs-hook-test.bats`, `CLAUDE.md`, `AGENTS.md`, `.claude/skills/update-docs/SKILL.md`, `.claude/skills/test-first/SKILL.md`, `.claude/skills/verify-change/SKILL.md` |
| sandbox-image | Draft | 1 | shared-files | `Dockerfile`, `.dockerignore`, `.gitattributes`, `sandbox/entrypoint.sh`, `sandbox/ado-env.sh`, `sandbox/toolchain/.gitkeep`, `tests/sudo-test.bats`, `tests/image-test.bats`, `tests/helpers/sandbox.bash` |
| egress-proxy | Draft | 1 | shared-files | `proxy/Dockerfile`, `proxy/squid.conf`, `proxy/start.sh`, `proxy/blocked-report.sh`, `proxy/health.sh`, `network/allowlist.txt`, `tests/proxy-test.bats`, `tests/fixtures/proxy/**` |
| runner-plan | Draft | 1 | shared-files | `bin/run-pipeline.py`, `bin/orchestrator/__init__.py`, `bin/orchestrator/load.py`, `bin/orchestrator/validate.py`, `bin/orchestrator/plan.py`, `tests/runner-plan-test.bats`, `tests/fixtures/runner-plan/**` |
| fixtures | Draft | 1 | shared-files | `examples/**`, `tests/fixtures/pipelines/**`, `tests/fixtures-test.bats`, `scripts/check-conventions.sh`, `tests/check-conventions-test.bats`, `biome.json` |
| service-connections | Draft | 1 | shared-files | `bin/connections.py`, `sandbox/connections/**`, `tests/service-connections-test.bats`, `tests/fixtures/service-connections/**`, `tests/helpers/connections.bash` |
| compose-network | Draft | 2 | sandbox-image, egress-proxy | `compose.yaml`, `tests/network-test.bats`, `tests/helpers/network.bash`, `tests/fixtures/network/**` |
| runner-exec | Draft | 2 | runner-plan, sandbox-image | `sandbox/run-job.py`, `sandbox/runner/__init__.py`, `sandbox/runner/job.py`, `sandbox/runner/expand.py`, `sandbox/runner/conditions.py`, `sandbox/runner/logcmd.py`, `tests/runner-exec-test.bats`, `tests/fixtures/runner-exec/**` |
| host-wrapper | Draft | 2 | sandbox-image, egress-proxy | `bin/run-sandbox`, `tests/wrapper-test.bats`, `tests/helpers/wrapper.bash`, `tests/fixtures/wrapper/**`, `.gitignore` |
| toolchain-args | Draft | 2 | sandbox-image | `sandbox/toolchain/*.sh`, `tests/toolchain-test.bats`, `README.md` |
| pipeline-mode | Draft | 3 | runner-exec, compose-network, host-wrapper, fixtures, service-connections | `bin/orchestrator/pipeline.py`, `bin/orchestrator/report.py`, `tests/pipeline-mode-test.bats`, `tests/pipeline-test.bats`, `tests/fixtures/pipeline-mode/**` |
| host-wrapper-ps1 | Draft | 3 | host-wrapper | `bin/run-sandbox.ps1`, `tests/wrapper-ps1-test.bats`, `tests/fixtures/wrapper-ps1/**` |

Table format: one row per spec file `<spec>.md`; values in a cell are comma-separated; `-` means none; `Owns` globs are in backticks, and `*` matches across `/`. `scripts/check-specs.sh` (run by `scripts/check-docs.sh`) fails when a row and its spec differ.

## Rules

1. **Template.** Every spec has a title, a `Status: <s>   Wave: <n>   Depends on: <list>` line, and exactly these level-2 headings, in order: Goal, Scope, Owns, Interface, Acceptance, Stress cases, Decisions, Open. Use `###` inside a section.
2. **Status** is one of `Draft`, `Ready`, `Building`, `Done`. Every spec starts as Draft. A spec can't be Ready while its Open section has questions; only the repository owner answers them (`AGENTS.md`, "The owner's questions are the owner's").
3. **Waves.** A spec's wave is later than the wave of every spec it depends on. Wave 0 must be done before any wave 1 task starts.
4. **Depends on** names specs, and may add `interfaces §N` for the interface sections the spec builds against. No cycles.
5. **Owns** lists, one `` - `glob` `` per line, every file the task may create or edit, and no others. No file is owned by two specs. A task that needs a file it doesn't own stops and asks.
6. **Not owned by any build task:** this folder, `docs/architecture.md`, `docs/network.md`, `docs/layout.md` and `docs/decisions/` records. Doc changes that follow a merged spec go through the update-docs skill as a separate change. One exception: shared-files owns this table's file, `README.md`, to make it generated, and may replace the architecture §9 table with a generated block once ([0055](../decisions/0055-dated-decision-records-generated-registries.md)).
7. **Acceptance** and **Stress cases** are numbered; each item is one testable statement that becomes one bats test, written first (test-first skill). `HRn` means `AGENTS.md` hard requirement n.
8. **Decisions** links merged records only. A question that depends on an unmerged or Proposed decision is listed under Open.
9. **Status changes** are made only by the coordinator, at merge, in the spec file and this table together; workers never edit a spec's Status ([0055](../decisions/0055-dated-decision-records-generated-registries.md)). Build branches don't edit this folder. Once shared-files is built, this table is generated from the spec files, so a status change touches only the spec.
