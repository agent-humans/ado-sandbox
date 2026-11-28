---
name: update-docs
description: How to update documentation in ci-sandbox. Use whenever a change touches AGENTS.md or anything in docs/ — new requirements, scope changes, design decisions, renamed files, or answers to open questions. Every docs update starts at AGENTS.md and flows down through docs/.
---

# Updating docs in ci-sandbox

## The rule

**Every docs update starts at `AGENTS.md` and flows down through `docs/`.**

`AGENTS.md` is the source of truth for what ci-sandbox is and the rules for building it. The files in `docs/` explain and expand on it. They must never contradict it. A change is made in `AGENTS.md` first, then carried into each file in `docs/` that it affects.

```text
AGENTS.md               rules, scope, requirements, layout, conventions
   │
   ▼
docs/decisions/         records: why each decision was made (append-only once decided)
   │
   ▼
docs/architecture.md    design, diagrams, decision summary, open questions
   │
   ▼
docs/*.md               any other docs (each listed in AGENTS.md)
```

This applies even when the request names only one doc. For example, "add X to architecture.md" still starts with checking whether `AGENTS.md` has to change.

## What belongs where

| Kind of content | `AGENTS.md` | `docs/` |
| --- | --- | --- |
| Goals, scope, non-goals | Short statement | Full explanation and reasoning |
| Hard requirements and invariants | Yes, as rules | Referenced, with why they exist |
| Supported and rejected inputs (step types, pipeline features) | The list | Behavior details and edge cases |
| Repository layout and file names | Yes | Only where the design needs them |
| Conventions (shell, Python, line endings, naming) | Yes | No |
| How to verify changes (tests) | Yes | No |
| Things not to do | Yes | No |
| Diagrams, run flows, component internals | No | Yes |
| Key decisions and alternatives considered | No | Yes |
| Open questions | No | Yes |

If content changes something an agent must **do or not do**, it goes in `AGENTS.md`. If it only explains **how or why**, it can live only in `docs/`.

## Hard limit: `AGENTS.md` is at most 500 lines

`AGENTS.md` must never be longer than **500 lines**, as counted by `wc -l AGENTS.md`. This is a hard limit, not a target. Agents load the whole file into context on every task, so it has to stay short.

When a change would push `AGENTS.md` over 500 lines, move content out:

1. **Pick what to move.** Choose the longest section that is detail rather than rule, for example a long supported-features table, step-by-step behavior, or examples.
2. **Move it to a docs entry.** Put it in the existing doc that covers that topic, or create a new `docs/<topic>.md` with a `# Title`, `**Status:**` and `**Last updated:**` lines.
3. **Leave a short summary behind.** In `AGENTS.md`, keep the rules from that section as a few lines, then a link: `Details: [docs/<topic>.md](docs/<topic>.md)`. Hard requirements and "things not to do" always stay in `AGENTS.md`, in full.
4. **Register the doc.** Add any new doc to the documentation table in `AGENTS.md`.
5. **Count again.** Repeat until `wc -l AGENTS.md` reports 500 or fewer.

Never meet the limit by joining lines, deleting rules, or squeezing tables onto fewer lines. Always move content to `docs/`.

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
- If the change creates, renames or removes a doc in `docs/`, update the documentation list in `AGENTS.md`.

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

First run `bash scripts/check-docs.sh` and `bash scripts/check-guards.sh`, and fix everything they report. In Claude Code, hooks run them after each `.md` edit and before the turn ends, but run them yourself anyway. `check-docs.sh` checks the line limit, stale terms, doc registration, relative links, decision record numbering, explicit status, and append-only history for decided records (through git), and whether progress.md is newer than every changed file. `check-guards.sh` checks that the hooks and enforcement are still switched on.

If the change renames or removes something (a file, flag, step type or command), add the old name to `scripts/docs-stale-terms.txt` with a comment, so it can't come back.

Then confirm the things the script can't check:

- [ ] `wc -l AGENTS.md` is **500 or less**. If not, follow [Hard limit](#hard-limit-agentsmd-is-at-most-500-lines) before doing anything else.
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
- The line count of `AGENTS.md` after the change (for example, `AGENTS.md: 241 / 500 lines`), and any content you moved to `docs/` to stay under the limit.
- Which docs changed, with one line each.
- Anything you found that conflicts, or that you couldn't resolve, as a question.

## Style for all docs

- Plain Markdown. ASCII diagrams in fenced code blocks, so they render everywhere without extensions.
- Present tense for the design ("the proxy denies"), even before it's built. Mark planning documents with a `**Status:**` line.
- Name real files, flags and commands in backticks, exactly as they appear in the repository.
- LF line endings, UTF-8.
- No secrets, tokens or internal URLs in examples.
