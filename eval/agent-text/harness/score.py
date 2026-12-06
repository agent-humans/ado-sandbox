"""Joins automated and judge items, unblinds, and applies the prune rule
(preregistration.md, "Prune rule").

Usage: python3 -I score.py <auto-dir> <judge-dir> <key-file> <out-dir>
Writes <out-dir>/raw-scores.csv and <out-dir>/summary.json, and prints the
decision.
"""

import csv
import json
import os
import statistics
import sys

auto_dir, judge_dir, key_file, out_dir = sys.argv[1:5]
key = {}
with open(key_file) as f:
    for row in csv.DictReader(f):
        key[row["id"]] = row["run"]
run_to_id = {v: k for k, v in key.items()}

rows = []
for name in sorted(n for n in os.listdir(auto_dir) if n.endswith(".json")):
    auto = json.load(open(os.path.join(auto_dir, name)))
    run = auto["run"]
    task, cond, rep = run.split("-")
    rid = run_to_id[run]
    judge = json.load(open(os.path.join(judge_dir, f"{rid}.json")))
    items = dict(auto["items"])
    for k, v in judge["scores"].items():
        items[k] = int(v["score"])
    rows.append({"id": rid, "run": run, "task": task, "condition": cond, "replicate": int(rep),
                 "total": sum(items.values()), **items})

fields = ["id", "run", "task", "condition", "replicate", "total"] + sorted({k for r in rows for k in r} - {"id", "run", "task", "condition", "replicate", "total"})
with open(os.path.join(out_dir, "raw-scores.csv"), "w", newline="") as f:
    w = csv.DictWriter(f, fieldnames=fields, restval="")
    w.writeheader()
    for r in sorted(rows, key=lambda r: (r["task"], r["condition"], r["replicate"])):
        w.writerow(r)

med = {c: statistics.median([r["total"] for r in rows if r["condition"] == c]) for c in "ABC"}
per_task = {t: {c: statistics.median([r["total"] for r in rows if r["condition"] == c and r["task"] == t]) for c in "ABC"}
            for t in sorted({r["task"] for r in rows})}
step1 = "B" if med["B"] - med["C"] >= 2 else "C"
step2 = "A" if med["A"] - med[step1] >= 2 else step1
summary = {"median": med, "per_task_median": per_task, "n": {c: sum(r["condition"] == c for r in rows) for c in "ABC"},
           "step1": f"B - C = {med['B'] - med['C']}: keep {step1}",
           "step2": f"A - {step1} = {med['A'] - med[step1]}: keep {step2}", "winner": step2}
json.dump(summary, open(os.path.join(out_dir, "summary.json"), "w"), indent=2)
print(json.dumps(summary, indent=2))
