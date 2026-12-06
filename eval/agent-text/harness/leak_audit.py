"""Leak audit (preregistration.md, "Leak audit").

Usage: python3 -I leak_audit.py <runs-dir>
For each run's transcript.jsonl, lists the instruction files the agent opened
through a tool (Read, Grep, Glob, Bash commands naming the file, Skill calls),
plus the run's turns, cost and duration. Prints JSON.
"""

import json
import os
import re
import sys

runs_dir = sys.argv[1]
TEXT = [
    "AGENTS.md", "CLAUDE.md", "README.md", "docs/progress.md", "docs/architecture.md", "docs/network.md",
    "docs/layout.md", "docs/decisions/README.md", "docs/session-log.md", "docs/failures.md",
    ".claude/skills/update-docs/SKILL.md", ".claude/skills/test-first/SKILL.md",
    ".claude/skills/verify-change/SKILL.md", ".claude/skills/customize-toolchain/SKILL.md",
]
RECORD = re.compile(r"docs/decisions/(\d{4})-[a-z0-9-]+\.md")


def touched(text):
    found = set()
    for t in TEXT:
        if t in text or (t.startswith(".claude/skills/") and f"skills/{t.split('/')[2]}" in text):
            found.add(t)
    for m in RECORD.finditer(text):
        found.add(f"decision {m.group(1)}")
    return found


report = {}
for run in sorted(os.listdir(runs_dir)):
    path = os.path.join(runs_dir, run, "transcript.jsonl")
    if not os.path.isfile(path):
        continue
    opened, edited, skills, stats = set(), set(), set(), {}
    for line in open(path, encoding="utf-8", errors="replace"):
        try:
            ev = json.loads(line)
        except json.JSONDecodeError:
            continue
        if ev.get("type") == "result":
            stats = {k: ev.get(k) for k in ("num_turns", "total_cost_usd", "duration_ms", "is_error", "subtype")}
        if ev.get("type") != "assistant":
            continue
        for block in ev.get("message", {}).get("content", []):
            if block.get("type") != "tool_use":
                continue
            name, inp = block.get("name"), block.get("input", {})
            if name == "Skill":
                skills.add(inp.get("skill", ""))
                continue
            if name in ("Edit", "Write", "MultiEdit"):
                edited |= touched(inp.get("file_path", ""))
                continue
            opened |= touched(json.dumps(inp))
    report[run] = {"opened": sorted(opened), "edited": sorted(edited), "skills_invoked": sorted(skills), **stats}

print(json.dumps(report, indent=2))
