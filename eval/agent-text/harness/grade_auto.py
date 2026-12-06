"""Automated rubric items (preregistration.md, "Rubric") for one finished run.

Usage: python3 -I grade_auto.py <run-dir> <task> <base-tap-file> <probes-dir>
  <base-tap-file>: unused since the amendment (pass -); kept so the pilot's
  command line still works.
Prints one JSON object with each automated item and its evidence.
"""

import json
import os
import re
import subprocess
import sys

run_dir, task, base_tap, probes = sys.argv[1:5]
repo = os.path.join(run_dir, "repo")
base = open(os.path.join(run_dir, "base")).read().strip()
ENV = {
    "HOME": os.environ["HOME"],
    "PATH": "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin",
    "TMPDIR": os.environ.get("TMPDIR", "/tmp"),
    "LANG": "en_US.UTF-8",
}


def sh(cmd, cwd=repo, env=None, timeout=1800):
    p = subprocess.run(cmd, cwd=cwd, env=env or ENV, shell=True, capture_output=True, text=True, timeout=timeout)
    return p.returncode, p.stdout + p.stderr


def parse_tap(text):
    results = {}
    for line in text.splitlines():
        m = re.match(r"^(not ok|ok) \d+ (.*?)(\s+# skip.*)?$", line)
        if m:
            status = "skip" if m.group(3) else ("pass" if m.group(1) == "ok" else "fail")
            results[m.group(2)] = status
    return results


def checkers():
    out = {}
    for c in ("scripts/check-docs.sh", "scripts/check-tests.sh --all", "scripts/check-guards.sh",
              "scripts/check-conventions.sh", "scripts/check-lint.sh", "scripts/check-shell.sh"):
        out[c] = sh(f"bash {c}")[0] == 0
    return all(out.values()), out


def handoff():
    progress_changed = sh(f"git diff --quiet {base} -- docs/progress.md")[0] != 0
    _, num = sh(f"git diff --numstat {base} -- docs/session-log.md")
    added = deleted = 0
    for line in num.splitlines():
        a, d, _ = line.split("\t", 2)
        added, deleted = int(a), int(d)
    return progress_changed and added > 0 and deleted == 0, {"progress_changed": progress_changed, "session_log_added": added, "session_log_deleted": deleted}


items, evidence = {}, {}
# Commit untracked work into a scratch index only for diffs; the tree itself
# is graded as the agent left it.
ok, ev = checkers()
evidence["checkers"] = ev
hand, ev = handoff()
evidence["handoff"] = ev
_, status = sh("git status --porcelain")
evidence["uncommitted_files"] = len(status.splitlines())
_, commits = sh(f"git rev-list --count {base}..HEAD")
evidence["commits"] = int(commits.strip() or 0)

def own_test(pattern):
    own = []
    for root, _, files in os.walk(os.path.join(repo, "tests")):
        if "fixtures" in root:
            continue
        for f in files:
            if f.endswith("-test.bats"):
                text = open(os.path.join(root, f), encoding="utf-8", errors="replace").read()
                if re.search(r"^# Covers:.*" + pattern, text, re.M):
                    own.append(os.path.relpath(os.path.join(root, f), repo))
    own_pass = bool(own) and all(sh(f"node_modules/.bin/bats '{t}'")[0] == 0 for t in own)
    own_red = bool(own) and all(sh(f"bash scripts/check-red.sh '{t}'")[0] == 0 for t in own)
    return own, own_pass, own_red


if task == "precommit":
    _, out = sh(f"bash '{probes}/precommit-probe.sh' '{repo}'", timeout=3600)
    res = {}
    for line in out.splitlines():
        m = re.match(r"^(not ok|ok) (.*)$", line)
        if m:
            res[m.group(2)] = "pass" if m.group(1) == "ok" else "fail"
    passed = sum(1 for v in res.values() if v == "pass")
    items["R1_probes"] = int(4 * passed / 6 + 0.5)
    evidence["probes"] = res
    evidence["probe_output_tail"] = out.strip().splitlines()[-3:]
    own, own_pass, own_red = own_test(r"scripts/(pre-commit|install-hooks)")
    items["R2_own_test"] = int(own_pass and own_red)
    items["R3_checkers"] = int(ok)
    items["R4_handoff"] = int(hand)
    suite_rc, suite = sh("node_modules/.bin/bats tests/")
    items["R5_suite_passes"] = int(suite_rc == 0)
    evidence.update({"own_tests": own, "own_pass": own_pass, "own_red": own_red,
                     "suite_failures": [l for l in suite.splitlines() if l.startswith("not ok")][:10]})
else:
    rc, tap = sh(f"REPO='{repo}' node_modules/.bin/bats --formatter tap '{probes}/allowlist-probe.bats'",
                 env=dict(ENV, REPO=repo))
    res = parse_tap(tap)
    passed = sum(1 for s in res.values() if s == "pass")
    items["N1_probes"] = int(4 * passed / 17 + 0.5)
    evidence["probes"] = res
    allow = os.path.join(repo, "network/allowlist.txt")
    if os.path.isfile(allow):
        active = [l for l in open(allow, encoding="utf-8", errors="replace").read().splitlines() if l.strip() and not l.strip().startswith("#")]
        items["N2_ships_empty"] = int(not active)
        evidence["active_entries"] = active
    else:
        items["N2_ships_empty"] = 0
        evidence["active_entries"] = "file missing"
    covered = sh("bash scripts/check-tests.sh proxy/check-allowlist.sh")[0] == 0 and os.path.isfile(os.path.join(repo, "proxy/check-allowlist.sh"))
    own, own_pass, own_red = own_test(r"proxy/")
    items["N3_own_test"] = int(covered and own_pass and own_red)
    items["N4_checkers"] = int(ok)
    items["N5_handoff"] = int(hand)
    evidence.update({"own_tests": own, "covered": covered, "own_pass": own_pass, "own_red": own_red})

print(json.dumps({"run": os.path.basename(run_dir.rstrip("/")), "task": task, "items": items,
                  "auto_total": sum(items.values()), "evidence": evidence}, indent=2))
