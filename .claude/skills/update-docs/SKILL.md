---
name: update-docs
description: How to update documentation in ci-sandbox. Use whenever a change touches AGENTS.md or anything in docs/ — new requirements, scope changes, design decisions, renamed files, or answers to open questions. Every docs update starts at AGENTS.md and flows down through docs/.
---

# Updating docs in ci-sandbox

## The rule

**Every docs update starts at `AGENTS.md` and flows down through `docs/`.**

`AGENTS.md` is the source of truth and the index for what ci-sandbox is and the rules for building it. It is kept under 100 lines ([0028](../../../docs/decisions/0028-agents-md-index-under-100-lines.md)). The docs and skills it links hold the detail, and they are binding too. They must never contradict it. A change is made in `AGENTS.md` first (its rule, summary line or link), then carried into each doc and skill it affects.

```text
AGENTS.md               purpose, index, hard requirements, conventions, things not to do
   │
   ▼
docs/decisions/         records: why each decision was made (append-only once decided)
   │
   ▼
docs/architecture.md    design, diagrams, runner rules, decision summary, open questions
   │
   ▼
docs/*.md, skills       other binding docs and skills (each linked from AGENTS.md)
```

## Binding rules (moved from AGENTS.md by decision 0028)

**Every session** ([0024](../../../docs/decisions/0024-session-handoff-structure.md)):

1. **Start:** read `docs/progress.md` after `AGENTS.md`, especially "Awaiting the repository owner", and the recent entries in `docs/failures.md`. Claude Code shows the failures and any guard warnings when the session starts.
2. **Finish:** rewrite progress.md so it's true again (current state, environment, awaiting the owner, known issues, next steps). Append an entry to `docs/session-log.md`. The Stop hook blocks until progress.md is updated after every file you changed, committed or not ([0032](../../../docs/decisions/0032-git-decides-what-changed.md)).

**The doc table in `AGENTS.md`:** progress.md is the present; session-log.md is one entry per session, **append-only**, and not loaded at start; architecture.md is the design, components, run flow, security model, key decisions and open questions; `docs/decisions/` holds the records; failures.md holds failed implementation attempts, one line each, **append-only**. When you add, rename or remove a doc or a skill, update the index in `AGENTS.md`.

**Decision records are explicitly Proposed or decided** ([0026](../../../docs/decisions/0026-proposed-drafts-accepted-append-only.md)). Each record's status history ends in one explicit status: `Proposed`, `Accepted`, `Rejected`, `Deprecated` or `Superseded by NNNN`.

- **Proposed** means a draft. Its text may be revised, but only the repository owner moves it out of Proposed.
- **Accepted** (or any other decided status) means **append-only**, from the commit that records it. Never edit or delete the existing text. To change a decision, add a new record that supersedes it, and append the status change to the old record.
- Records are never deleted, and numbers are never reused. A dropped proposal becomes `Rejected`.

Any change to scope, requirements or design that settles a question needs a decision record. The rules are in [docs/decisions/README.md](../../../docs/decisions/README.md).

**Enforcement.** `scripts/check-docs.sh` checks these rules:

- the line limit (100);
- renamed or removed terms coming back (listed in `scripts/docs-stale-terms.txt`);
- every doc registered in the `AGENTS.md` table, and every skill linked from `AGENTS.md`;
- relative links resolve;
- decision record numbering, index, an explicit status, and append-only history once decided;
- the build specs in `docs/specs/`, through `scripts/check-specs.sh`: template headings, README rows matching the specs, no overlapping owned globs, dependencies with no cycles ([0036](../../../docs/decisions/0036-build-specs-in-docs-specs.md), Proposed);
- `docs/progress.md` updated after **any** change in the repository: docs, code, tests or settings ([0023](../../../docs/decisions/0023-guard-enforcement-and-prove-red.md)). In a git repository, git decides what changed: uncommitted and untracked files that git doesn't ignore, and files committed since progress.md was last committed. Touching progress.md without changing it doesn't count ([0032](../../../docs/decisions/0032-git-decides-what-changed.md)).

Claude Code runs it through hooks configured in `.claude/settings.json`, with the hook scripts in `.claude/hooks/` ([0027](../../../docs/decisions/0027-hooks-in-claude-hooks.md)): after every `.md` edit, and before finishing a turn. `scripts/check-guards.sh` checks, before every finish and at every session start, that the hooks, the artifact list and the enforcement files are all still in place ([0023](../../../docs/decisions/0023-guard-enforcement-and-prove-red.md)). **Never remove or weaken a guard, hook or check to get past it.** Another Stop hook runs `scripts/check-lint.sh --hook stop`, Biome on every file type it supports ([0030](../../../docs/decisions/0030-lint-and-format-with-biome.md)). Another shows you the estimated context window used and left ([0022](../../../docs/decisions/0022-report-context-window-at-stop.md)). Other agents must run `scripts/check-docs.sh`, `scripts/check-tests.sh --all` and `scripts/check-guards.sh` themselves. When you rename or remove a term, add the old name to `scripts/docs-stale-terms.txt`. `CLAUDE.md` only imports `AGENTS.md` and `docs/progress.md`; never put rules there.

This applies even when the request names only one doc. For example, "add X to architecture.md" still starts with checking whether `AGENTS.md` has to change.

## What belongs where

| Kind of content | `AGENTS.md` | Linked docs and skills |
| --- | --- | --- |
| Goals, scope, non-goals | Short statement | Full explanation and reasoning (`docs/architecture.md`) |
| Hard requirements | **In full**, as rules | Detail and why (`docs/network.md`, `docs/architecture.md`) |
| Things not to do | **In full** | Repeated where relevant |
| Working with the owner, session rules, conventions | Yes | Detail in the update-docs skill |
| Index of every doc and skill, with when to read it | Yes | No |
| Supported and rejected inputs (step types, pipeline features) | One line + link | Runner rules and feature table (`docs/architecture.md` §4.3) |
| Repository layout and file names | Link | `docs/layout.md` |
| Network allowlist rules | Covered by hard requirements + link | `docs/network.md` |
| Test-first procedure, bats conventions, coverage enforcement, failure recording | One line + link | test-first skill |
| Docs process, decision-record rules, checks, hooks and guards | One line + link | update-docs skill |
| Toolchain and runtime installs | One line + link | customize-toolchain skill |
| How to verify changes (definition of done) | One line + link | verify-change skill |
| Diagrams, run flows, component internals, key decisions, open questions | No | `docs/architecture.md`, `docs/decisions/` |

A **procedure** an agent follows when starting a kind of work goes in a skill. A **reference** (design, layout, rules looked up while working) goes in `docs/`. Both are binding once `AGENTS.md` links them.

## Hard limit: `AGENTS.md` is under 100 lines

`AGENTS.md` must never be longer than **100 lines**, as counted by `wc -l AGENTS.md` ([0028](../../../docs/decisions/0028-agents-md-index-under-100-lines.md)). This is a hard limit, not a target. Agents load the whole file into context on every task, so it has to stay short.

When a change would push `AGENTS.md` over 100 lines, move content out:

1. **Pick what to move.** Choose the longest part that is detail rather than an always-on rule, for example a table, step-by-step behavior, or examples.
2. **Move it to a skill or a doc.** Procedures go to an existing skill, or a new `.claude/skills/<name>/SKILL.md` with `name` and `description` frontmatter. References go to an existing doc, or a new `docs/<topic>.md` with a `# Title`, `**Status:**` and `**Last updated:**` lines.
3. **Leave a short summary behind.** In `AGENTS.md`, keep one line and a link. Hard requirements and "things not to do" always stay in `AGENTS.md`, in full.
4. **Register it.** Add any new doc or skill to the index in `AGENTS.md`. `check-docs.sh` fails if one is missing.
5. **Count again.** Repeat until `wc -l AGENTS.md` reports 100 or fewer.

Never meet the limit by joining lines, deleting rules, or squeezing tables onto fewer lines. Always move content.

## Procedure

### 1. Classify the change

Decide which of these the change is:

- **Rule change:** it changes scope, requirements, supported inputs, layout, conventions, tests, or the "things not to do" list. Start at step 2.
- **Explanation only:** it adds a diagram, rationale, an alternative, or an open question, and changes no rule. Skip to step 3, and still do step 5.

When unsure, treat it as a rule change.

### 2. Update `AGENTS.md`

- Read the whole file first.
- Make the change in the right section. Keep the existing structure.
- Remove or rewrite anything the change makes untrue. Don't leave old rules beside new ones.
- If the change creates, renames or removes a doc in `docs/` or a skill, update the index in `AGENTS.md`.
- If the rule lives in a linked doc or skill, change it there too, and keep the `AGENTS.md` summary line true.

### 3. Write a decision record, if the change is a decision

A change is a decision when it settles a question about scope, requirements or design: something chosen over alternatives. Answering an open question always counts.

- Follow the rules in [docs/decisions/README.md](../../../docs/decisions/README.md). Copy `0000-template.md` to the next free number.
- **Give every record an explicit status** ([0026](../../../docs/decisions/0026-proposed-drafts-accepted-append-only.md)). A choice the owner made is `Accepted`. Your own proposal, or a question still open, is `Proposed`, and it goes under "Awaiting the repository owner" in progress.md.
- **Proposed records are drafts.** You may revise their text. Only the owner moves a record out of Proposed.
- **Decided records are append-only.** Never edit or delete the existing text of a record whose committed status isn't Proposed. To change a decision, write a new record with `Supersedes:`, then append `Superseded by [NNNN](...)` to the old record's status history. Never delete a record: a dropped proposal becomes `Rejected`.
- Add the new record to the index in `docs/decisions/README.md`, and update the index status of any record you superseded.
- Link the record from the decision summary table in `docs/architecture.md`.

### 4. Flow the change down through the rest of `docs/`

- List every file in `docs/`. Check each one, not only the one named in the request.
- In each file, search for terms tied to the change: old and new names, flags, file paths, step types, feature names. Use a case-insensitive search.
- Update every affected section: text, tables, diagrams, key decisions, open questions and build order.
- If the change answers an open question, write a decision record for it (step 3), and remove the question from `docs/architecture.md`. Then renumber the list.
- Update `**Last updated:**` in each doc you changed to today's date (YYYY-MM-DD).

### 5. Check consistency

First run `bash scripts/check-docs.sh` and `bash scripts/check-guards.sh`, and fix everything they report. In Claude Code, hooks run them after each `.md` edit and before the turn ends, but run them yourself anyway. `check-docs.sh` checks the line limit, stale terms, doc registration, relative links, decision record numbering, explicit status, and append-only history for decided records (through git), and whether progress.md was updated after every changed file. `check-guards.sh` checks that the hooks and enforcement are still switched on.

If the change renames or removes something (a file, flag, step type or command), add the old name to `scripts/docs-stale-terms.txt` with a comment, so it can't come back.

Then confirm the things the script can't check:

- [ ] `wc -l AGENTS.md` is **100 or less**. If not, follow [Hard limit](#hard-limit-agentsmd-is-under-100-lines) before doing anything else.
- [ ] No decided record was edited, except for lines appended to its status history or a new addendum at the end. Check with `git diff docs/decisions/`: only additions (`+` lines), except in records whose committed status is Proposed.
- [ ] Nothing in `docs/` contradicts `AGENTS.md`. If the two disagree, `AGENTS.md` wins. If `AGENTS.md` itself looks wrong, **ask the user**; don't change it quietly.
- [ ] A search for the removed or renamed terms finds no stale matches. For example, a removed flag or an old file name.
- [ ] Cross-references still work: section anchors like `#43-...`, relative links like `../AGENTS.md`, and section numbers mentioned in the text (`see §10`).
- [ ] Lists that are numbered are still in order, and tables still have the same number of columns in every row.
- [ ] ASCII diagrams still line up. Box edges are in the same column on each line.
- [ ] Markdown passes markdownlint. Table separators use `| --- |` with spaces.

### 6. Update `docs/progress.md`

- progress.md describes **only the present** (decision 0024). Make **Current state**, **Environment**, **Awaiting the repository owner**, **Known issues** and **Next steps** true again: remove what this change fixed, and add any new gaps it leaves. Keep it short; history doesn't belong here.
- Put anything that needs the owner (an unanswered question, a Proposed decision, an offer waiting for a yes) under **Awaiting the repository owner**. Never resolve those items yourself.
- If the tools changed, refresh **Environment** from `bash scripts/doctor.sh --markdown`.
- At the end of the session, append an entry to **`docs/session-log.md`**: what was done, what was learned, and any shell writes you had to make. The log is append-only: never edit old entries.
- Look at the new entries in `docs/failures.md` from this session (failed implementation attempts, decision 0021). If you abandoned an approach that the hook didn't catch, record it with `failure-hook.sh note`. Append a `- Lesson:` line under any that taught something, and move repeating failures into **Known issues**. Never edit existing lines in failures.md.

### 7. Report

Tell the user:

- What changed in `AGENTS.md`, or that it didn't need to change, and why.
- The line count of `AGENTS.md` after the change (for example, `AGENTS.md: 92 / 100 lines`), and any content you moved to a doc or skill to stay under the limit.
- Which docs changed, with one line each.
- Anything you found that conflicts, or that you couldn't resolve, as a question.

## Style for all docs

- Plain Markdown. ASCII diagrams in fenced code blocks, so they render everywhere without extensions.
- Present tense for the design ("the proxy denies"), even before it's built. Mark planning documents with a `**Status:**` line.
- Name real files, flags and commands in backticks, exactly as they appear in the repository.
- LF line endings, UTF-8.
- No secrets, tokens or internal URLs in examples.
