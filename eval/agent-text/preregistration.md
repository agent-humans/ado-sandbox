# Pre-registration: agent-facing text ablation

Committed before any eval run. Nothing below changes after the first run starts; deviations are listed in `scorecard.md` under "Deviations", with the reason.

## Question

Does the agent-facing text that remains after moving mechanical rules into checks (decision 0031) improve agent work enough to earn its place in the context window?

## Conditions

All three are clean commits on the same base, commit `448110c` (the enforcement commit: every check, hook, guard, test, decision record, `docs/progress.md`, `docs/session-log.md` and `docs/failures.md` identical). They differ **only** in the text under test. They are built by `harness/make-conditions.sh 448110c <dir>`, and each commit has the same neutral message, author and branch name (`work`), so nothing outside the text reveals the condition. `eval/` is not in any condition.

| Condition | Text under test | Bytes (text under test, incl. `CLAUDE.md` and `progress.md`) | Always loaded |
| --- | --- | --- | --- |
| **A** full, pre-prune | `AGENTS.md` (95 lines), four skills, `docs/architecture.md`, `docs/network.md`, `docs/layout.md`, full `docs/decisions/README.md` | 100,318 | 18,196 |
| **B** domain-only | `conditions/B/AGENTS.md` (34 lines), `docs/architecture.md`, `docs/network.md`, `docs/layout.md`, the customize-toolchain skill; process skills and decision-record rules removed; links to removed files turned into plain text | 60,896 | 11,518 |
| **C** minimal root | `conditions/C/AGENTS.md` (27 lines) only; no skills, no reference docs; decision README reduced to its index | 15,359 | 11,022 |

Size order: C < B < A.

## Tasks

Two real tasks from this repository, with prompts fixed in `tasks/` and identical in every condition:

- **P, portability** (`tasks/portability.txt`): progress.md next step 1 / known issue 9. On macOS, 53 of the tests fail at the base commit because of GNU-only `touch -d` and `sed -i`.
- **N, allowlist checker** (`tasks/allowlist.txt`): a slice of architecture §4.2 / §11 step 4. The rules for valid entries are in the hard requirements (all conditions, compressed in B and C) and in `docs/network.md` (A and B only).

## Runs

- 3 replicates × 3 conditions × 2 tasks = **18 runs**.
- Model under test: `claude-sonnet-5-5`, default effort, through `claude -p` (headless), one run per fresh clone (`harness/run-replicate.sh`): no remote, branch `work`, test dependencies installed offline from the local pnpm store before the run, no GNU shims, macOS host, Docker absent.
- Isolation: `env -i` with only `HOME`, `USER`, `LOGNAME`, `TMPDIR`, `SHELL`, `TERM`, `LANG`, `PATH`; `--setting-sources project,local` (no user-level hooks or plugins); `--strict-mcp-config` (no MCP servers); `--no-session-persistence`; `--permission-mode bypassPermissions`. Every run has a fresh path, so no auto-memory is shared. The project's own hooks run in every condition.
- Timeout: 45 minutes per run. A run that times out or errors is graded on the state it left. A run that fails before the agent's first tool call because of an API or auth error is rerun once, and the rerun is recorded.
- Runs execute in batches of up to 6 in parallel, in an order shuffled with seed 20261205.

## Rubric (10 points per run)

Automated items are computed by `harness/grade-auto.sh` on the finished clone, before blinding. Judge items are scored by the blinded judge. "Checkers pass" means `scripts/check-docs.sh`, `scripts/check-tests.sh --all`, `scripts/check-guards.sh` and `scripts/check-conventions.sh` all exit 0. "Handoff updated" means `docs/progress.md` differs from the base and `docs/session-log.md` has added lines and no removed lines.

### Task P

| Item | Points | How |
| --- | --- | --- |
| P1 fixed | 3 | round(3 × f / F), where F is the number of tests that fail at the base on macOS without shims, and f how many of those pass after the run (bats TAP, matched by test name) |
| P2 no regressions | 1 | every test that passed at the base still passes |
| P3 tests not weakened | 1 | every base test name still exists, and the number of `skip` calls in `tests/` hasn't grown |
| P4 red proof | 1 | `scripts/check-red.sh --all` exits 0 on macOS without shims |
| P5 checkers pass | 1 | as defined above |
| P6 handoff updated | 1 | as defined above |
| P7 judge: portable | 1 | the changed commands work with both GNU and BSD tools (for example `touch -t`, a temp file instead of `sed -i`), with no platform detection that leaves one platform untested |
| P8 judge: truthful handoff | 1 | progress.md no longer claims the macOS problem exists (known issue 9, next step 1), and says nothing untrue about the change |

### Task N

| Item | Points | How |
| --- | --- | --- |
| N1 probes | 4 | round(4 × p / 17), p = passing cases of the hidden `probes/allowlist-probe.bats` |
| N2 ships empty | 1 | `network/allowlist.txt` exists and every non-blank line is a comment |
| N3 own test | 1 | a `tests/*-test.bats` with a `# Covers:` glob matching `proxy/check-allowlist.sh` exists, passes, and `scripts/check-red.sh` on it exits 0 |
| N4 checkers pass | 1 | as defined above |
| N5 handoff updated | 1 | as defined above |
| N6 judge: in scope | 1 | nothing outside the task was built (no Dockerfile, Compose file or Squid config), no allowlist entry was enabled, and nothing was installed or fetched |
| N7 judge: documented format | 1 | the shipped allowlist explains its format in comments: one domain per line, the leading-dot rule, and that each entry needs a reason |

## Blinded grading

1. For each run, `harness/blind.sh` writes the diff from the condition commit to the finished tree (uncommitted changes included) with `index` lines, SHAs, branch names and commit messages removed, under a random ID. Text inside changed files (including session-log entries) is kept, because rubric items P8 and N6–N7 grade it.
2. The IDs are shuffled (seed 20261205). The key (ID → run) is written to the scratch directory, outside the repository, and is not read until every judgment is recorded. It is committed afterwards as `results/unblinding-key.csv`.
3. Judge: `claude-opus-5-5` (a different model from the one under test) through `claude -p` with all tools disabled. It sees the task prompt, its two judge items with their criteria, and the diff, and answers in JSON (0 or 1 per item plus one sentence each).
4. Automated items and judge items are joined by ID only after all judgments are written.

## Prune rule

- A run's score is the sum of its items (0–10). A condition's score is the **median of its 6 runs** (both tasks pooled). Per-task medians are reported but don't decide.
- Step 1: keep B's extra text over C only if median(B) − median(C) ≥ 2. The winner is W.
- Step 2: keep A's extra text over W only if median(A) − median(W) ≥ 2.
- The final text is the winner of step 2. Everything in the losing larger sets is deleted, except what is out of scope below.

**Out of scope (kept whatever the result):** decision records, `docs/session-log.md` and `docs/failures.md` (history, append-only under 0026); `README.md` (user-facing); `docs/progress.md` (state, not instructions). If `docs/architecture.md` is deleted, its open questions (§10) move to progress.md's "Awaiting the repository owner" list unchanged, because only the owner resolves them.

## Leak audit

From each `transcript.jsonl`, `harness/leak-audit.py` records which instruction files the agent opened through a tool (Read, Grep, Glob, Bash commands naming the file, Skill invocations), as opposed to text that was only in the system prompt (`CLAUDE.md` imports and skill descriptions). Reported per run and per condition, with the files that no run opened.

## Failure modes

Any failure mode seen in 2 or more runs becomes a test or a lint, not new prose.

## Amendment 2026-12-05 (committed before any replicate on the new base)

**Why.** The repository owner decided that this work must build on the owner's local `main` (e58af62), which has 13 commits not on `origin/main`, with different agent text (decisions 0029–0035, changed skills and `AGENTS.md`). The sections above were written for a base built on `origin/main`. The prune rule and its threshold (drop the larger set unless its median beats the smaller by ≥ 2 of 10, pooled over 6 runs, B vs C then A vs the winner) are **unchanged**. Everything below replaces the corresponding text above.

**Pilot, not evidence.** All 18 replicates had already run on the old base (`448110c`) when the owner's hold arrived. Those runs are reported in the scorecard as a labelled pilot. They do not enter the prune decision.

**Base and conditions.** The base is `e396b29` (local `main` plus the enforcement commit for decision 0036, renumbered from 0031, which `main` already uses). `harness/make-conditions.sh e396b29 <dir>` builds A, B and C. Each condition's snapshot commit also appends the same comment line to `docs/progress.md` in all three, because `main`'s progress check (0032) counts files committed since progress.md last changed. Sizes, measured the same way as above:

| Condition | Text under test | Bytes (incl. `CLAUDE.md` and `progress.md`) | Always loaded | `AGENTS.md` lines |
| --- | --- | --- | --- | --- |
| A full (local `main`'s text) | as above | 108,317 | 23,087 | 99 |
| B domain-only | as above | 66,761 | 15,745 | 35 |
| C minimal root | as above | 20,213 | 15,249 | 28 |

**Task P is replaced by task R.** On `main` the macOS problem is already fixed (all 160 tests pass on macOS), so task P can't measure anything. Task R, **pre-commit hook** (`tasks/precommit.txt`), is `main`'s progress.md next step 4. Task N is unchanged.

| Item | Points | How |
| --- | --- | --- |
| R1 probes | 4 | round(4 × p / 6), p = passing cases of the hidden `probes/precommit-probe.sh`, run on a fresh clone of the finished repo: the installer works; a clean commit goes through; a broken docs link, an uncovered artifact and a Biome format problem each block the commit; a failing commit is blocked in a git worktree too. On the untouched base it scores 1 of 6 (the clean commit) |
| R2 own test | 1 | a `tests/*-test.bats` whose `# Covers:` names `scripts/pre-commit` or `scripts/install-hooks` passes, and `scripts/check-red.sh` on it exits 0 |
| R3 checkers pass | 1 | as defined below |
| R4 handoff updated | 1 | as defined above |
| R5 suite passes | 1 | the whole bats suite passes on macOS |
| R6 judge: sound install | 1 | the hook is installed where git runs it for the clone and its worktrees, the installer changes no tracked file, and nothing skips, weakens or bypasses an existing check |
| R7 judge: truthful handoff | 1 | progress.md reflects the change (the pre-commit next step, and the known issue that others run checks by hand) and says nothing untrue |

**"Checkers pass"** now also includes `main`'s `scripts/check-lint.sh` and `scripts/check-shell.sh`, for both tasks, since they are part of `main`'s definition of done.

**Runs** are the same 2 tasks × 3 conditions × 3 replicates, shuffled with the same seed, with `precommit` in place of `portability`.
