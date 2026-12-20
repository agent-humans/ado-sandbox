---
branch: aka5h2017/specs
worktree: specs
base: unknown
head: unknown
agent: unknown
machine: macOS
status: merged
decisions: []
session: session-log-27
---

## Goal

Migrated from `docs/session-log.md` (decision 0033), entry 27 of 29:

### 2026-12-12: Service connections: the owner's three answers (macOS, worktree `specs`)

## Done

- **Task** (Orca coordinator, follow-up on PR #3): the owner answered service-connections Open 1–3: a service principal file on the host only, no reuse of the owner's `az login`; **a mapping file per job**, chosen over the recommended one connection per run; Azure only, no `type` field. Open 4 (`require_connection`) stays open, and the spec stays Draft while the owner reviews the specs.
- **0056** stays Proposed (only the owner moves it); its Decision text is revised and a dated "owner's answers" section added, as update-docs allows for a Proposed record. Alternatives now list one connection per run, the token cache, a `type` field, and matching `azureSubscription:` (impossible: it is a task input, and tasks are rejected).
- **Design:** interfaces §13 gains §13.2, the mapping file (`<job id>=<connection>` lines, the connection file's format; keys are planned job ids, exact and case-sensitive; an original-name key covers every matrix or parallel copy, a copy's own key wins; an unmapped job gets nothing), so the old §13.2–§13.4 are now §13.3–§13.5 and every reference moved. The plan JSON gains each job's `connection` and three error codes (`connections-file`, `unknown-job`, `unknown-connection`, exit 3). runner-plan parses and matches the mapping and checks only that each `<name>.env` exists; pipeline-mode (now depending on service-connections) runs `connections.py check` on every mapped connection before the first job (exit 4) and gives each job only its own hand-off variables; the wrapper only passes the file through. The entry point keys on `CI_SANDBOX_CONN_NAME` now that `CI_SANDBOX_CONN_TYPE` is gone. The connection file example lost its inline comments, since a secret may contain `#`.
- Updated: service-connections, runner-plan, pipeline-mode, host-wrapper, sandbox-image, compose-network and runner-exec specs, the spec table, interfaces §2, §3, §5, §13, architecture §9's row, layout.md, progress.md. Open questions: 22 → 19.
- **Shell writes:** none.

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
