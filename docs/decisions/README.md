# Decision records

**Last updated:** 2026-12-20

This folder is the permanent log of decisions about ci-sandbox: what was decided, why, and what was rejected. Records are short. Each is explicitly **Proposed** (a draft) or decided, and decided records are **append-only** ([0026](0026-proposed-drafts-accepted-append-only.md)).

## Rules

1. **One decision per file.** New records are named by date and slug, `YYYY-MM-DD-<slug>.md`, for example `2026-12-12-proxy-per-run.md` ([0055](0055-dated-decision-records-generated-registries.md)). The date is the record's `Date:` line; the slug is lowercase letters, digits and hyphens, and no two dated records share one. Numbered records end at 0062. The records before then keep their `NNNN-short-slug.md` names, for example `0012-bash-only-steps.md`, and no new numbered record is added. Link a record by its file name.
2. **An explicit status.** The last line of every record's `## Status history` is one of `Proposed`, `Accepted`, `Rejected`, `Deprecated` or `Superseded by <record>`. `scripts/check-docs.sh` fails a record without one.
3. **Proposed records are drafts.** While the committed status is `Proposed`, the text may be revised. Agents may write and revise Proposed records, but only the repository owner moves a record out of Proposed, by appending the new status.
4. **Decided records are append-only.** Once a status other than `Proposed` is committed, the existing text is never edited or deleted. Two kinds of change are allowed, and both only add lines at the end:
   - **Status changes:** append a line to the record's `## Status history`, for example `- 2027-03-02: Superseded by [0021](0021-fresh-container-per-job.md)`.
   - **Corrections:** append a dated `## Addendum YYYY-MM-DD` section, for broken links or factual slips. An addendum never changes the decision.
5. **Changing a decided record means a new record.** The new record says `Supersedes: [NNNN](...)` and explains what changed. Then append `Superseded by` to the old record's status history.
6. **No record is deleted.** A dropped proposal is marked `Rejected`.
7. **Record rejected options too**, when they were seriously considered. A `Rejected` record stops the same question from being argued again without new information.
8. **Start from the template:** copy [0000-template.md](0000-template.md) to `YYYY-MM-DD-<slug>.md`. Fill in its `Summary:` line (`<Decision>: <Chosen>`), which becomes the record's row in the `docs/architecture.md` §9 summary. Keep records short: one screen is the target.
9. **Flow:** a decision that changes a rule goes into `AGENTS.md` first, then down through `docs/`, as the [update-docs skill](../../.claude/skills/update-docs/SKILL.md) describes. The record holds the reasoning. `AGENTS.md` holds the resulting rule. `docs/architecture.md` holds the design.
10. **No personal names, secrets or internal URLs.** Use roles, such as "Repository owner".

This README is the one file in the folder that is edited in place, and its index is generated: never edit the index by hand. After adding a record or changing its status history, run `bash scripts/gen-registries.sh`, which rewrites the index below and the §9 summary from the records' headers (`scripts/check-docs.sh` fails while either is out of date).

## Status lifecycle

```text
Proposed ──▶ Accepted ──▶ Deprecated
    │            │
    │            └──────▶ Superseded by NNNN
    └──▶ Rejected
```

| Status | Meaning |
| --- | --- |
| Proposed | A draft under discussion. Its text may be revised. Code may follow it provisionally |
| Accepted | In force. `AGENTS.md` and `docs/` must agree with it |
| Rejected | Considered and turned down. Kept so the question isn't reopened without new information |
| Deprecated | No longer applies, and nothing replaces it (for example, a feature was removed) |
| Superseded by NNNN | Replaced by a newer record |

## Areas

Each record has one area, so related decisions can be found together.

| Area | Covers | Decisions to expect |
| --- | --- | --- |
| `scope` | What ci-sandbox is and isn't | Project name; supporting another CI format |
| `platform` | Docker, images, Compose, host OS support | Base image; ARM64 images; Compose version |
| `sandbox` | The container's user, filesystem and limits | sudo; CPU and memory limits; directory layout |
| `network` | Egress, the proxy and the allowlist | Proxy choice; SNI checking; allowlist profiles |
| `pipeline` | How YAML is read and run | Input format; step types; job isolation; condition syntax |
| `toolchain` | What is installed in the image, and how | Optional build args; proxy settings for Java and Maven |
| `dev-experience` | Wrappers, commands, output, Windows support | CLI flags; full-YAML download helper; Windows paths |
| `testing` | How ci-sandbox itself is tested | Network tests; acceptance pipelines |
| `docs` | How documentation is kept | AGENTS.md rules; this folder |

## Index

| # | Decision | Area | Status |
| --- | --- | --- | --- |
| [0001](0001-record-architecture-decisions.md) | Record architecture decisions | docs | Superseded by 0026 |
| [0002](0002-docker-container-as-sandbox.md) | Use a Docker container as the sandbox | platform | Accepted |
| [0003](0003-pin-latest-ubuntu-lts.md) | Pin the base image to the latest Ubuntu LTS | platform | Accepted |
| [0004](0004-non-root-user-with-sudo.md) | Run steps as a non-root user with passwordless sudo | sandbox | Accepted |
| [0005](0005-egress-through-allowlist-proxy.md) | Allow outbound traffic only through an allowlist proxy | network | Accepted |
| [0006](0006-squid-as-egress-proxy.md) | Use Squid as the egress proxy | network | Accepted |
| [0007](0007-no-tls-interception.md) | Filter HTTPS by host name without decrypting it | network | Accepted |
| [0008](0008-plain-text-allowlist.md) | Keep the allowlist as a plain-text domain list in the repository | network | Accepted |
| [0009](0009-docker-compose-orchestration.md) | Use Docker Compose to run the sandbox and proxy | platform | Accepted |
| [0010](0010-project-name-ci-sandbox.md) | Name the project ci-sandbox | scope | Accepted |
| [0011](0011-fully-built-yaml-primary-input.md) | Run fully built ADO YAML as the primary input | pipeline | Accepted |
| [0012](0012-bash-only-steps.md) | Support bash steps only; never support ADO tasks | pipeline | Accepted |
| [0013](0013-agents-md-source-of-truth.md) | AGENTS.md is the source of truth, capped at 500 lines | docs | Superseded by 0028 |
| [0014](0014-one-container-per-run.md) | Run all jobs of a pipeline in one container | pipeline | Rejected (see 0038) |
| [0015](0015-enforce-docs-rules-with-checks.md) | Enforce the docs rules with a check script and Claude Code hooks | docs | Accepted |
| [0016](0016-test-first.md) | Write the test first, then the artifact that passes it | testing | Accepted |
| [0017](0017-enforce-test-presence-with-hooks.md) | Enforce test presence with a check script and Claude Code hooks | testing | Superseded by 0018 |
| [0018](0018-test-files-end-in-test.md) | Test files are named `<name>-test.sh` or `<name>-test.py` | testing | Superseded by 0019 |
| [0019](0019-bats-core-for-tests.md) | Write all tests in bats-core, as `<name>-test.bats` | testing | Superseded by 0025 |
| [0020](0020-record-every-failure.md) | Record every failure in an append-only `docs/failures.md` | dev-experience | Superseded by 0021 |
| [0021](0021-failures-are-implementation-failures.md) | `docs/failures.md` records failed implementation attempts only | dev-experience | Superseded by 0033 |
| [0022](0022-report-context-window-at-stop.md) | Show the context window used and left when each turn ends | dev-experience | Accepted |
| [0023](0023-guard-enforcement-and-prove-red.md) | Guard the enforcement, prove tests can fail, and track every change | testing | Accepted |
| [0024](0024-session-handoff-structure.md) | Keep the session handoff short, explicit and current | docs | Superseded by 0033 |
| [0025](0025-install-bats-with-pnpm.md) | Install bats-core and its libraries with pnpm | testing | Superseded by 0029 |
| [0026](0026-proposed-drafts-accepted-append-only.md) | Proposed records are drafts; decided records are append-only | docs | Accepted |
| [0027](0027-hooks-in-claude-hooks.md) | Keep the Claude Code hook scripts in `.claude/hooks/` | dev-experience | Accepted |
| [0028](0028-agents-md-index-under-100-lines.md) | AGENTS.md is a short index under 100 lines; detail lives in linked docs and skills | docs | Accepted |
| [0029](0029-pin-pnpm-without-corepack.md) | Pin pnpm with `packageManager`, without corepack | testing | Superseded by 0034 |
| [0030](0030-lint-and-format-with-biome.md) | Lint and format with Biome | dev-experience | Accepted |
| [0031](0031-work-in-worktrees-merge-locally.md) | Work in worktrees; merge locally when the checks pass | dev-experience | Accepted |
| [0032](0032-git-decides-what-changed.md) | Git decides which files changed for the progress check | dev-experience | Superseded by 0033 |
| [0033](0033-one-file-per-session-no-shared-files.md) | One file per session; no file that every session edits | docs | Accepted |
| [0034](0034-install-bats-from-github-tags.md) | Install bats from its GitHub tags through pnpm | testing | Accepted |
| [0035](0035-shellcheck-on-the-host.md) | Install ShellCheck on the host, at least version 0.10 | dev-experience | Accepted |
| [0036](0036-enforce-rules-as-code-prune-text-by-eval.md) | Enforce rules as code, and keep agent-facing text only when an eval shows it helps | docs | Accepted |
| [0037](0037-proxy-per-run.md) | Start and stop the egress proxy with each run | network | Accepted |
| [0038](0038-fresh-container-per-job.md) | Run each job in a fresh container | pipeline | Accepted |
| [0039](0039-host-side-orchestrator.md) | Orchestrate jobs from the host in Python | pipeline | Accepted |
| [0040](0040-fresh-workspace-copy-per-job.md) | Give each job a fresh copy of the workspace; only artifacts come back | sandbox | Accepted |
| [0041](0041-check-tls-sni.md) | Check the TLS SNI against the allowlist, without decrypting | network | Accepted |
| [0042](0042-proxy-unaware-tools-documented.md) | Document proxy settings for proxy-unaware tools; preconfigure only on demand | toolchain | Accepted |
| [0043](0043-single-allowlist-file.md) | Keep one allowlist file; no profiles | network | Accepted |
| [0044](0044-hosted-agent-resource-limits.md) | Limit each job's container to a hosted agent's size by default | sandbox | Accepted |
| [0045](0045-ado-only-until-second-format.md) | Build for ADO only; no pluggable parser until a second format is needed | scope | Accepted |
| [0046](0046-native-builds-amd64-arm64.md) | Build images natively on amd64 and arm64 hosts | platform | Accepted |
| [0047](0047-windows-path-spike.md) | Spike Windows path handling before building the wrappers | dev-experience | Accepted |
| [0048](0048-document-full-yaml-download.md) | Document how to get the full YAML; no fetch helper | dev-experience | Accepted |
| [0049](0049-reject-container-jobs-and-services.md) | Reject `container:` jobs and `services:` for now | pipeline | Accepted |
| [0050](0050-tests-run-on-host.md) | Run the test suite on the host | testing | Accepted |
| [0051](0051-numbered-run-folders-in-checkout.md) | Keep each run's results in a numbered folder in the ci-sandbox checkout | dev-experience | Superseded by 0053 |
| [0052](0052-own-compose-project-per-concurrent-run.md) | Give each concurrent run its own numbered Compose project | platform | Accepted |
| [0053](0053-run-folders-grouped-by-repository.md) | Group run folders by the pipeline's repository | dev-experience | Accepted |
| [0054](0054-build-specs-in-docs-specs.md) | Plan the build as checked specs in docs/specs/ | docs | Accepted |
| [0055](0055-dated-decision-records-generated-registries.md) | Name new decision records by date and slug, and generate the shared tables | docs | Accepted |
| [0056](0056-local-service-connections-for-az.md) | Local service connections for az | pipeline | Accepted |
| [0057](0057-bash-steps-call-script-files.md) | Bash steps in examples and fixtures call a script file; no inline bash | testing | Accepted |
| [0058](0058-allowlist-entries-follow-fqdn-conventions.md) | Allowlist entries follow FQDN conventions | network | Accepted |
| [0059](0059-ado-placement-keys-accepted-with-warning.md) | Keys that only place a run in ADO are accepted with a warning; nothing is ignored silently | pipeline | Accepted |
| [0060](0060-fixed-vsts-uid-and-run-folder-cleanup.md) | `vsts` has the fixed UID and GID 1001; the wrapper cleans run folders | sandbox | Accepted |
| [0061](0061-acceptance-pipelines-and-expected-results.md) | Acceptance pipelines: where expected results come from, and a synthetic Azure pipeline | testing | Accepted |
| [0062](0062-exclude-fixture-yaml-from-biome.md) | Exclude example and fixture pipelines from Biome | dev-experience | Accepted |
