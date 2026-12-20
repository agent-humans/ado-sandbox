---
branch: aka5h2017/specs
worktree: specs
base: unknown
head: unknown
agent: unknown
machine: macOS
status: merged
decisions: []
session: session-log-28
---

## Goal

Migrated from `docs/session-log.md` (decision 0033), entry 28 of 29:

### 2026-12-13: The owner's spec-review answers (macOS, worktree `specs`)

## Done

- **Task** (Orca coordinator, PR #3, not merged; no spec Status changed): write the owner's review-page answers of 2026-12-13 into the specs and remove the answered Open items.
- **Decisions** (Accepted, the owner's): **0057** bash steps in examples and fixtures are one call to a script file, enforced by `scripts/check-conventions.sh` (not added to `AGENTS.md`, which is at 100/100 lines; the owner said the check alone is then enough); **0058** allowlist entries lowercased, one trailing dot stripped, then the grammar, trailing comments refused; **0059** ADO placement keys (`trigger`, `pr`, `schedules`, `pool`, `resources.pipelines`, `lockBehavior`; job-level `pool`, `workspace`, `uses`, `templateContext`, `cancelTimeoutInMinutes`) accepted with one warning each, everything else unsupported still rejected; **0060** `vsts` UID/GID 1001 and `run-sandbox clean`; **0061** expected results recorded from ADO for real pipelines, by hand for synthetic ones, and `synthetic-azure-bash` counts as an acceptance pipeline, real ones added later; **0062** `examples/pipelines/` and `tests/fixtures/` excluded from Biome. **0056** (Proposed) gained the owner's acceptance of the `require_connection` skip.
- **Specs:** egress-proxy (normalization acceptance 17, stress 3 and 9), runner-plan (acceptance 11 rewritten, 32–34, stress 13), sandbox-image (acceptance 24–25, stress 9), host-wrapper (`clean`: acceptance 23–28, stress 9–11), host-wrapper-ps1 (`clean` parity), fixtures (rewritten: `synthetic-azure-bash`, the inline-bash check, `biome.json`; Open emptied), service-connections (`require_connection` in a new `tests/helpers/connections.bash`), pipeline-mode (results-fidelity answered; acceptance 23–24 for the Azure pipeline), runner-exec (0057 note). interfaces §1, §2, §5.1–§5.3, §8 (example block has no inline explanations), §10, §12. Also architecture §4.1, §4.3, §4.4, §4.5, §9; network.md; layout.md; the test-first skill's skip line. Open questions: 19 → 11. The owner's "stress case 6" for service-connections is its real sign-in case, numbered 7.
- **Ownership:** fixtures now owns `biome.json`, `scripts/check-conventions.sh` and `tests/check-conventions-test.bats`; service-connections owns `tests/helpers/connections.bash`. `scripts/check-tests.sh` has no skip rule, so nothing there changes; the allowed skips are listed in the test-first skill and architecture §4.5.
- **Shell writes:** one, by mistake: the first egress-proxy edit was applied with an exact-string Python replacement instead of Edit. The docs hook didn't run on it; I ran `check-docs.sh` and `check-specs.sh` by hand afterwards, and corrected the acceptance numbering it got wrong with Edit.

## Verified and not verified

Not recorded separately in the session log. See Done.

## Failed attempts

None recorded in this entry.

## Learned

See Done.

## Handoff

None: migrated from the session log, whose entries had no handoff of their own.

## Shell writes

See Done; none recorded otherwise.
