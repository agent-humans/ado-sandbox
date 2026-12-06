"""Blinds the finished runs for the judge (preregistration.md, "Blinded grading").

Usage: python3 -I blind.py <runs-dir> <blind-dir> <key-file>
For every run, writes <blind-dir>/<ID>.diff: the diff from the condition
commit to the finished tree, uncommitted and untracked files included, with
index lines (blob SHAs) removed. No commit messages, SHAs or branch names are
included. IDs are assigned after shuffling with the pre-registered seed; the
key (ID,run) goes to <key-file>, which must be outside the repository until
grading is done.
"""

import os
import random
import re
import subprocess
import sys
import tempfile

runs_dir, blind_dir, key_file = sys.argv[1:4]
os.makedirs(blind_dir, exist_ok=True)
runs = sorted(d for d in os.listdir(runs_dir) if os.path.isfile(os.path.join(runs_dir, d, "base")))
random.Random(20261205).shuffle(runs)

key = ["id,run"]
for i, run in enumerate(runs, 1):
    rid = f"R{i:02d}"
    repo = os.path.join(runs_dir, run, "repo")
    base = open(os.path.join(runs_dir, run, "base")).read().strip()
    with tempfile.TemporaryDirectory() as tmp:
        env = dict(os.environ, GIT_INDEX_FILE=os.path.join(tmp, "index"))
        subprocess.run(["git", "read-tree", "HEAD"], cwd=repo, env=env, check=True)
        subprocess.run(["git", "add", "-A"], cwd=repo, env=env, check=True)
        diff = subprocess.run(["git", "diff", "--cached", "--no-color", base], cwd=repo, env=env,
                              check=True, capture_output=True, text=True).stdout
    diff = "\n".join(l for l in diff.splitlines() if not re.match(r"^index [0-9a-f]+\.\.[0-9a-f]+", l))
    diff = re.sub(r"\b[0-9a-f]{40}\b", "<sha>", diff)
    with open(os.path.join(blind_dir, f"{rid}.diff"), "w") as f:
        f.write(diff + "\n")
    # The task is not the blinded factor (it is obvious from the diff); the
    # judge needs it to pick the rubric items.
    with open(os.path.join(blind_dir, f"{rid}.task"), "w") as f:
        f.write(run.split("-")[0] + "\n")
    key.append(f"{rid},{run}")

with open(key_file, "w") as f:
    f.write("\n".join(key) + "\n")
print(f"blind: {len(runs)} diffs in {blind_dir}; key in {key_file}")
