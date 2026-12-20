---
branch: repo-status-review
worktree: unknown
base: unknown
head: unknown
agent: unknown
machine: unknown
status: merged
decisions: []
session: session-log-23
---

## Goal

Migrated from `docs/session-log.md` (decision 0033), entry 23 of 29:

### 2026-11-28: Session 5 (planning: open questions and Proposed decisions settled)

## Done

- **Planning session, docs only.** The owner answered all 12 open questions in architecture §10 and the Proposed 0014, through multiple-choice questions with a recommendation each.
- **0014 Rejected:** the owner chose a fresh container per job (0038). Follow-ups the owner also chose: the orchestrator runs on the host in Python (0039, `bin/run-pipeline.py`, with `sandbox/run-job.py` in each container); each job gets a fresh copy of the workspace from a read-only mount, and only each job's `/__w/1/a` comes back to the host (0040).
- **Other decisions, all Accepted:** proxy per run (0037); SNI peek, then splice or terminate, never bump (0041); proxy-unaware tools documented, preconfigured only on demand (0042); one allowlist file (0043); 2 CPUs and 7 GB per job by default (0044); ADO only until a second format (0045); native amd64 and arm64 builds (0046); Windows path spike before the wrappers (0047); no full-YAML fetch helper (0048); `container:` and `services:` rejected for now (0049); tests on the host (0050).
- **Learned while writing 0041:** an SNI check closes SNI-based fronting but not Host-header fronting inside the TLS stream, which only decryption could see. §7 now says so.
- **Flowed down:** `AGENTS.md` (jobs and mounting convention, Python on the host, the no-fetch rule naming `sandbox/` and `bin/run-pipeline.py`, sandbox containers in plural, the §4.3 anchor), architecture (§2–§11; §4.3 renamed "Entry point and pipeline runner"; the run-flow diagram replaced by numbered steps), `network.md`, `layout.md`, the customize-toolchain (architectures, proxy-unaware tools), verify-change (SNI cases, both architectures, per-job isolation) and test-first skills, `README.md`, and stale terms (`sandbox/run-pipeline.py`, `all jobs share one container`, `allowlist.d/`, `fetch-full-yaml`).
- **New open questions,** added to §10 and progress.md: where the results folder lives by default, and concurrent runs under the fixed Compose project name.
- No artifacts, no builds, no shell writes to the repository.
- **Results folder settled** (0051): the owner chose `runs/<n>/` in the ci-sandbox checkout (git-ignored), numbered per run, one subfolder per job, kept until deleted. "Second run is appended with the numerical" was clarified as run-folder numbering only, so concurrent runs stay open in §10. Updated architecture (§6, §8, §9, §10), `layout.md`, `README.md` and progress.md. `.gitignore` gets `runs/` when the runner is built.
- **Concurrent runs and run grouping.** The owner chose its own Compose project per concurrent run (0052: `ci-sandbox`, `ci-sandbox-2`, ...; `AGENTS.md` naming updated), and runs grouped under the pipeline's repository or a user-given name (0053: `runs/<repo>/<n>/`, `--repo <name>`), which supersedes 0051. Writing 0053 showed that no document says which host folder is the workspace, so that is a new open question in §10 and progress.md.
- **Shell write:** one `sed -i` on progress.md to bump two decision-number ranges, a slip; it should have been Edit. The content was checked afterwards, and the docs check ran on it.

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
