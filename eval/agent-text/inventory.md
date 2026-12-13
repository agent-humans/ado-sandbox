# Inventory of agent-facing text

Taken 2026-12-05 at the owner's local `main`, commit `e58af62` (before this change; redone after the rebase). Every file an agent loads or is told is binding. There is no `.agents/`, `.cursor/rules` or other agent config in the repository.

**Classes:** **a** restates code, a check, another doc or the harness: delete. **b** a machine can enforce it: turn it into a check (named), then delete the prose. **c** judgment or spec for code that doesn't exist yet: keep only if concise, and only if the ablation eval (`preregistration.md`) shows it helps. **h** history (append-only under decision 0026): out of scope.

## Files

| File | Bytes | Loaded | Class mix | Outcome |
| --- | --- | --- | --- | --- |
| `AGENTS.md` | 11,632 | always (via `CLAUDE.md`) | a, b, c | rewritten: see claims |
| `CLAUDE.md` | 190 | always | b | prose sentence → comment; "imports only" is now check-conventions rule 4 |
| `docs/progress.md` | 10,937 | always (via `CLAUDE.md`) | state | out of scope (state, rewritten each session) |
| `.claude/skills/update-docs/SKILL.md` | 14,955 | on demand; description always | a, b, c | eval decides |
| `.claude/skills/test-first/SKILL.md` | 11,889 | on demand; description always | a, b, c | eval decides |
| `.claude/skills/verify-change/SKILL.md` | 3,212 | on demand; description always | a, b, c | eval decides |
| `.claude/skills/customize-toolchain/SKILL.md` | 3,416 | on demand; description always | c (spec) | eval decides |
| `docs/architecture.md` | 34,919 | linked as binding | a, c (spec) | eval decides |
| `docs/network.md` | 3,216 | linked as binding | a, c (spec) | eval decides |
| `docs/layout.md` | 4,750 | linked as binding | a, c (spec) | eval decides |
| `docs/decisions/README.md` | 8,709 | linked | a, b | rules section: eval decides; index kept |
| `docs/decisions/0000`–`0035` | 82,215 | on demand | h | out of scope (append-only) |
| `docs/session-log.md` | 28,094 | not loaded | h | out of scope (0033 replaces it with per-session files) |
| `docs/failures.md` | 968 | shown at session start | h | out of scope (0033 retires it) |
| `README.md` | 3,808 | user-facing | — | out of scope |
| **Total binding text (excluding history)** | **108,317** (A, measured with `CLAUDE.md` and progress.md) | | | |

## Claims

| File | Claim | Class | Action |
| --- | --- | --- | --- |
| AGENTS.md | Purpose: network-restricted Docker sandbox for local ADO pipeline runs | c | keep, one sentence |
| AGENTS.md | It doesn't connect to ADO or register an agent | c | kept as "never run the real ADO agent" |
| AGENTS.md | Index table of docs and skills | a | delete; `check-docs.sh` still requires every doc to be listed |
| AGENTS.md | Index kept under 100 lines (0028) | b | already `check-docs.sh` rule 1; delete prose |
| AGENTS.md | Every session: read progress.md and recent failures | a | delete: `CLAUDE.md` imports progress.md; SessionStart hook prints failures |
| AGENTS.md | Finish: rewrite progress.md, append to session log | b/c | progress freshness is `check-docs.sh` rule 7 (Stop hook); 0033's `session.sh check` will enforce the rest once built; keep one line for the judgment part |
| AGENTS.md | Test first: failing test before artifact | b/c | coverage is `check-tests.sh` (PreToolUse blocks); red proof is `check-red.sh`; ordering is judgment: keep one line |
| AGENTS.md | Never weaken, skip or delete a test | c | keep (one clause) |
| AGENTS.md | If a test can't run, say the change is not verified | c | keep |
| AGENTS.md | Docs updates flow from AGENTS.md down | c | delete if eval shows no effect (process) |
| AGENTS.md | Scope/design changes need a decision record | c | keep, short |
| AGENTS.md | Record failed attempts in failures.md | a | delete: `failure-hook.sh` records them; keep the `note` command for abandoned approaches |
| AGENTS.md | Run tests directly, not piped | b | **new** `bash-hook.sh` blocks piped test runs; delete prose |
| AGENTS.md | Checks run through hooks; others run them themselves | b | **new** CI workflow runs them for everyone; list the commands once |
| AGENTS.md | Never remove or weaken a guard, hook or check | b/c | `check-guards.sh` blocks; keep one clause for intent |
| AGENTS.md | Planning days stay planning | c | keep |
| AGENTS.md | Ask before downloads, network, pushing, deleting history | c | keep |
| AGENTS.md | Never resolve owner's open questions or Proposed records | c | keep |
| AGENTS.md | Record owner decisions as decision records | c | keep |
| AGENTS.md | Answer questions directly; offer extra work in one line | a | delete: restates harness behavior |
| AGENTS.md | Change files with Edit/Write, not shell | b | **new** `bash-hook.sh` blocks `sed -i`/`perl -i`; Stop hooks catch the rest; delete prose |
| AGENTS.md | Commit at end once checks pass, with trailer; never push unasked | a | delete: restates harness rules |
| AGENTS.md | HR1 Docker + Compose only, no VMs or nested containers | c | keep (spec) |
| AGENTS.md | HR2 outbound only to allowlisted hosts; empty = offline | c | keep (spec; becomes `network-test.bats`) |
| AGENTS.md | HR3 enforced by network: no route out, proxy only | c | keep (spec) |
| AGENTS.md | HR4 base `ubuntu:26.04`, pinned, same for proxy | b | **new** check-conventions rule 7 (pinned `ubuntu:YY.MM`, same tag); delete |
| AGENTS.md | HR5 three input modes, one entry point and runner | c | keep (spec) |
| AGENTS.md | HR6 bash steps only; list of rejected steps; no skip flag | c | keep (spec; becomes `runner-test.bats`) |
| AGENTS.md | HR7 non-root user with NOPASSWD sudo | c | keep (spec; becomes `sudo-test.bats`) |
| AGENTS.md | HR7 no `--privileged`, no NET_ADMIN/NET_RAW | b | **new** check-conventions rule 8 on `compose.yaml`; keep one clause until `bin/` exists |
| AGENTS.md | HR8 exit codes propagate | c | keep (spec) |
| AGENTS.md | Shell: env bash shebang, `set -euo pipefail` | b | **new** check-conventions rule 1; delete |
| AGENTS.md | Shell: must pass `scripts/check-shell.sh` (ShellCheck 0.10+, 0035) | b | already `check-shell.sh`; **new** CI step runs it; delete prose |
| AGENTS.md | Lint and format with Biome, `pnpm lint` (0030) | b | already `check-lint.sh` (Stop hook) + **new** CI step; delete prose |
| AGENTS.md | Work in a worktree and branch, never on `main` (0031) | c | keep, one line |
| AGENTS.md | Merge into local `main` once verify-change passes there | c | keep, merged into the worktree line |
| AGENTS.md | Transition note: session steps move to `agent-sessions/` (0033) | c | keep one clause until 0033 is built |
| AGENTS.md | Python: stdlib + pyyaml, 3.12+ | b | **new** check-conventions rule 5 (imports); delete |
| AGENTS.md | Tests: bats only, no Python test frameworks | b | `check-tests.sh` (only `*-test.bats`) + **new** rule 6; delete |
| AGENTS.md | Host wrappers for Git Bash, WSL, Linux, macOS, PowerShell 5.1+ | c | keep (spec) |
| AGENTS.md | `.gitattributes` forces LF | b | **new** check-conventions rule 3; delete |
| AGENTS.md | Image and Compose names `ci-sandbox` | b/c | Compose name: rule 8; image names: keep one phrase |
| AGENTS.md | Workspace at `/__w/1/s`, artifacts at `/__w/1/a` | b/c | mount: rule 8; keep one clause |
| AGENTS.md | No secrets in images, allowlist, examples, tests | b | **new** check-conventions rule 10; delete |
| AGENTS.md | Don't attach sandbox to a network with a route out | c | keep (spec) |
| AGENTS.md | Don't add allowlist entries to pass a test | c | keep |
| AGENTS.md | No wildcards beyond leading dot, no IP/CIDR, ports 80/443 only | c | keep (spec; becomes the proxy's allowlist check) |
| AGENTS.md | Proxy never decrypts TLS, no proxy CA | c | keep (spec) |
| AGENTS.md | No installs in `entrypoint.sh` or `run-pipeline.py` | b | **new** check-conventions rule 9; delete |
| AGENTS.md | Don't remove sudo to harden | c | keep |
| AGENTS.md | Don't run `Agent.Listener` | c | keep (merged) |
| AGENTS.md | Don't silently ignore unsupported YAML | c | keep (spec) |
| AGENTS.md | No ADO tasks, shims, or skip flags (0012) | c | merged into HR6 |
| AGENTS.md | No template expansion or `${{ }}` (0011) | c | keep (spec) |
| CLAUDE.md | Only imports AGENTS.md and progress.md; no rules here | b | **new** check-conventions rule 4; sentence → comment |
| update-docs | Docs flow AGENTS.md → decisions → architecture → docs/skills (diagram) | c | eval decides |
| update-docs | Session start/finish rules | a | duplicate of AGENTS.md; hooks enforce progress |
| update-docs | Decision status lifecycle, Proposed = draft, decided = append-only | a/b | `check-docs.sh` rules 5–6 enforce; restates 0026 |
| update-docs | List of what check-docs checks | a | restates `scripts/check-docs.sh` |
| update-docs | Hooks and guards description | a | restates `.claude/settings.json` and `check-guards.sh` |
| update-docs | "What belongs where" table | c | eval decides |
| update-docs | 100-line limit procedure (move, summarize, register, count) | b/c | limit enforced; procedure is judgment: eval decides |
| update-docs | Never meet the limit by joining lines | c | eval decides |
| update-docs | Procedure §1–§7 (classify, update, record, flow down, check, progress, report) | a/c | checks in §5 restate `check-docs.sh`; rest eval decides |
| update-docs | Markdown style: ASCII diagrams, present tense, LF | b/c | LF is rule 3; rest eval decides |
| update-docs | Add removed terms to `docs-stale-terms.txt` | c | eval decides |
| update-docs | Report AGENTS.md line count to the user | a | `check-docs.sh` prints it |
| test-first | Red → artifact → green order | c | kept in root as one line |
| test-first | What counts as an artifact | a | restates `tests/artifact-paths.txt` |
| test-first | Test file naming `<name>-test.bats` | a | `check-tests.sh` only accepts these |
| test-first | Test names are requirement sentences | c | eval decides |
| test-first | Use bats-assert, load `helpers/common` | a | every existing test shows it |
| test-first | pnpm install details | a | restates `package.json`, `tests/run-all.sh` message |
| test-first | Docker tests tagged `docker`, `require_docker` | a | restates `tests/helpers/common.bash` |
| test-first | `# Covers:` line enforcement | a | `check-tests.sh` + PreToolUse hook |
| test-first | `# Requirement:` line in each test | b | **new** check-conventions rule 12 |
| test-first | Prove red with `check-red.sh` | b | CI runs `check-red.sh --all` |
| test-first | Failure recording rules | a | `failure-hook.sh` |
| test-first | Test location table (network, sudo, runner, pipeline) | c (spec) | eval decides |
| test-first | Never change a test and its artifact in the same step | c | eval decides |
| test-first | Never claim green without running tests | c | kept in root ("say it is not verified") |
| verify-change | Definition of done: compose build, network cases, sudo, build args, shellcheck, checks, red | a/c | checks and shellcheck now in CI; network/sudo cases are spec for unwritten tests: eval decides |
| verify-change | Commit at the end; never push | a | harness |
| customize-toolchain | Base packages, build args table, user section, derived images | c (spec) | eval decides (B keeps it) |
| customize-toolchain | Optional layers clean apt lists | b | could be a Dockerfile lint once a Dockerfile exists; eval decides now |
| customize-toolchain | Runtime installs: allowlisted hosts, `--packages` | c (spec) | eval decides |
| architecture.md | §1–2 problem, goals, non-goals | c | eval decides |
| architecture.md | §3 system overview diagram | c (spec) | eval decides |
| architecture.md | §4.1–4.2 image and proxy design | c (spec) | eval decides |
| architecture.md | §4.3 runner, run phases, step table, feature table | c (spec) | eval decides |
| architecture.md | §4.3 "Runner rules (binding)" | a | duplicates the run phases and feature table above it |
| architecture.md | §4.4 host wrapper | c (spec) | eval decides |
| architecture.md | §4.5 test suite conventions table | a | restates test-first, `check-tests.sh`, `check-red.sh`, `run-all.sh` |
| architecture.md | §5–6 run flow, filesystem layout | c (spec) | eval decides |
| architecture.md | §7 security model and invariants | c (spec) | eval decides; invariants 1–2 partly rule 8 |
| architecture.md | §8 configuration table (context window, failure log rows) | a | restates hooks |
| architecture.md | §9 key decisions summary | a | restates `docs/decisions/README.md` index |
| architecture.md | §10 open questions | c (owner's) | never deleted: move to progress.md if the doc goes |
| architecture.md | §11 build order | c | eval decides |
| network.md | Two networks, proxy, env vars, DNS | c (spec) | eval decides |
| network.md | Allowlist file format and rules, ships empty | c (spec) | eval decides; task N measures it |
| network.md | Blocked-host report | c (spec) | eval decides |
| layout.md | Planned file tree | a/c | existing part restates the tree; planned part is spec: eval decides |
| decisions/README.md | Rules 1–8 (naming, status, append-only, template) | a/b | `check-docs.sh` rules 5–6 enforce; restates 0026 |
| decisions/README.md | Status lifecycle and areas tables | c | eval decides |
| decisions/README.md | Index | — | kept (check-docs requires it) |
