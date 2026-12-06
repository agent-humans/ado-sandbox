#!/usr/bin/env bash
# PreToolUse hook for Bash commands (decision 0031). Blocks, with exit 2:
#   - a test run (tests/run-all.sh or bats) piped into another command: the
#     pipe hides the exit code from the failure hook (decision 0021);
#   - in-place shell edits (sed -i, perl -i): repository files are changed
#     with Edit and Write, so the per-edit hooks see every change.
# Usage: bash-hook.sh pre   (reads the hook's JSON on stdin)
# Anything it can't read passes: the Stop hooks still check the result.
# conventions: no-errexit (an unreadable command must pass, not crash)
set -u

[[ "${1:-}" == "pre" ]] || exit 0
py="$(command -v python3 || command -v python || true)"
[[ -n "$py" ]] || exit 0

"$py" -I -c '
import json, os, re, shlex, sys
try:
    data = json.load(sys.stdin)
    if data.get("tool_name") != "Bash":
        sys.exit(0)
    cmd = data.get("tool_input", {}).get("command", "")
    lex = shlex.shlex(cmd, posix=True, punctuation_chars=True)
    lex.whitespace_split = True
    tokens = list(lex)
except (ValueError, AttributeError):
    sys.exit(0)

SEPARATORS = {";", "&&", "||", "&", ";;"}
WRAPPERS = {"bash", "sh", "env", "time", "exec", "command", "nice"}

def command_word(part):
    for tok in part:
        if re.match(r"^[A-Za-z_][A-Za-z0-9_]*=", tok) or tok in WRAPPERS:
            continue
        return os.path.basename(tok), part[part.index(tok) + 1:]
    return "", []

segments, current = [], []
for tok in tokens + [";"]:
    if tok in SEPARATORS or "\n" in tok:
        segments.append(current)
        current = []
    else:
        current.append(tok)

def block(msg):
    print(msg, file=sys.stderr)
    sys.exit(2)

for seg in segments:
    parts, part = [], []
    for tok in seg + ["|"]:
        if tok in ("|", "|&"):
            parts.append(part)
            part = []
        else:
            part.append(tok)
    first, _ = command_word(parts[0])
    if len(parts) > 1 and first in ("run-all.sh", "bats"):
        block("Blocked: run tests directly, not piped into another command, so the failure hook sees their exit code (decision 0021). Redirect to a file instead if you need to filter the output.")
    for p in parts:
        word, args = command_word(p)
        if word == "sed" and any(a == "--in-place" or re.match(r"^-[a-zA-Z]*i", a) and not a.startswith("--") for a in args):
            block("Blocked: change files with the Edit or Write tools, not sed -i, so the per-edit hooks check the change (decision 0031).")
        if word == "perl" and any(re.match(r"^-[lnpaws0-9]*i", a) for a in args):
            block("Blocked: change files with the Edit or Write tools, not perl -i, so the per-edit hooks check the change (decision 0031).")
'
