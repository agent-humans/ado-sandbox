# 0018. Test files are named `<name>-test.sh` or `<name>-test.py`

- **Date:** 2026-11-27
- **Area:** testing
- **Deciders:** Repository owner
- **Supersedes:** [0017](0017-enforce-test-presence-with-hooks.md)

## Context

[0017](0017-enforce-test-presence-with-hooks.md) recognized test files by a `test_` prefix (`test_*`). The repository owner set the format to a `-test` suffix instead. The suffix matches the hyphenated names used elsewhere in the repository (`check-docs.sh`, `run-pipeline.py`, `run-sandbox`), and keeps a test next to its subject when sorted by name.

## Decision

Everything in 0017 still applies, except how test files are named:

- Test files are named **`<name>-test.sh`** or **`<name>-test.py`**, under `tests/` and outside `tests/fixtures/`. Examples: `tests/check-tests-test.sh`, `tests/network-test.sh`, `tests/unit/run-pipeline-test.py`.
- Only files with those names count for coverage. `test_*` files, and `*-test` files with other extensions, do not.
- Python test files can't be found by `unittest discover`, because hyphenated names aren't valid module names. Each one ends with `if __name__ == "__main__": unittest.main()` and is run directly: `python -I tests/unit/<name>-test.py`.

The rest of 0017 is restated here so this record stands alone:

- `tests/artifact-paths.txt` lists the artifacts.
- A test declares coverage with `# Covers: <glob>...`.
- `scripts/check-tests.sh` refuses uncovered artifacts.
- Hooks run it before every Edit or Write (blocking), and before finishing (a scan of every artifact).

New with this record: if `scripts/check-tests.sh` itself crashes (any exit code other than 0 or 1), the PreToolUse hook lets the write through with a warning, so the checker can be repaired. The Stop hook still blocks until it works. This was added after a broken checker blocked every edit, including the edits that would fix it.

## Consequences

- Test names read as `<subject>-test`, so they sort next to what they test.
- Python unit tests need a small runner, or must be run file by file. A `tests/run-all.sh` that runs every `*-test.sh` and `*-test.py` is the natural next step, written test-first.
- An agent could break the checker on purpose to get past the PreToolUse hook. The Stop hook still catches it.

## Alternatives considered

- **Keep `test_*`.** Rejected by the repository owner in favor of the `-test` suffix.
- **`<name>_test.py` for Python only, so `unittest discover` works.** Rejected: two naming formats in one repository. Running files directly is simple.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-11-27: Accepted
- 2026-11-27: Superseded by [0019](0019-bats-core-for-tests.md)
