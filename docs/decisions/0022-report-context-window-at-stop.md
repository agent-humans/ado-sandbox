# 0022. Show the context window used and left when each turn ends

- **Date:** 2026-11-27
- **Area:** dev-experience
- **Deciders:** Repository owner
- **Supersedes:** none

## Context

Long sessions fill the context window. When it runs out, the conversation gets compacted and detail is lost. The repository owner wanted to see how much context is left after each turn, so they can decide when to wrap up, hand off through `docs/progress.md`, or start a fresh session. Claude Code gives a Stop hook the transcript path, but not the remaining context.

## Decision

- A Stop hook, `scripts/hooks/context-hook.sh`, shows a one-line message to the user after every turn, for example `Context: 433.8k of 1000.0k used (43%), 566.2k left (estimate)`.
- **Used** is the token usage of the last main-thread assistant message in the transcript: input, cache read, cache creation and output tokens. Subagent (sidechain) messages are ignored.
- **The window** is a model-based assumption: 1M for model IDs ending in `[1m]` and for Claude 5 models (`claude-<family>-5…`), and 200k otherwise. `CI_SANDBOX_CONTEXT_WINDOW` overrides it. If usage is above the assumed window, the message says the window is unknown instead of showing more than 100%.
- The hook never blocks and never fails. Built test-first: `tests/context-hook-test.sh`.

## Consequences

- The user sees context use after every turn, at no cost to the conversation. The message goes to the user, not into Claude's context.
- **It's an estimate.** The window sizes are assumptions; the transcript doesn't record them. The Claude 5 rule comes from a real `claude-opus-5-5` session that went past 400k tokens. Auto-compaction may start before the window is full, so "left" is an upper bound.
- It depends on the transcript format: JSONL with `"type":"assistant"`, `message.usage` and `isSidechain`. If the format changes, the hook prints nothing; it doesn't print a wrong number.

## Alternatives considered

- **A status line instead of a Stop hook.** It would update continuously, but it's a personal setting, not project behavior. It can be added later alongside this.
- **Asking Claude to estimate its own context.** Rejected: not reliable.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-11-27: Accepted
