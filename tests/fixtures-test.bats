#!/usr/bin/env bats
# Requirement: docs/specs/fixtures.md (acceptance 1-12 and 17, stress cases
# 1-5): the acceptance pipelines and their expected results, in the format of
# docs/specs/interfaces.md section 12, checked for format, not behavior.
# Decisions 0057 (steps call script files), 0061 (where expected results come
# from, synthetic-azure-bash), 0062 (fixtures excluded from Biome); AGENTS.md
# "No secrets".
# Covers: examples/* biome.json
# Test names start with the spec item they check: "acceptance N" or "stress N".
# shellcheck disable=SC2016 # script text written for the fake az, never expanded here
# shellcheck disable=SC2030,SC2031 # each test sets its own T; bats runs tests in subshells

setup() {
  load helpers/common
}

# The synthetic cases docs/specs/fixtures.md Scope lists, by file name.
SYNTHETIC=(multistage failing-step task unexpanded continue-on-error output-variables matrix blocked azure-bash)

# fixtures_check <root> <rule>: runs one format rule over the fixtures in the
# repository at <root>, printing each problem; exits 1 when there are any.
fixtures_check() {
  # -P, not -I: yaml may be in the user's site-packages, which -I hides.
  run python3 -P - "$@" <<'PY'
import json, os, re, sys

root, rule = sys.argv[1], sys.argv[2]
os.chdir(root)
problems = []
bad = problems.append

PIPES, EXPECTED = "examples/pipelines", "tests/fixtures/pipelines"
KEYS = {"input", "mode", "args", "exitCode", "result", "jobs", "errorCodes", "outputContains", "blocked"}
MODES = {"pipeline", "steps", "script"}
EXIT_CODES = {0, 1, 2, 3, 4, 130}  # interfaces section 4
RESULTS = {"Succeeded", "SucceededWithIssues", "Failed", "Canceled", "Skipped"}
ERROR_CODES = {  # interfaces section 5.2
    "not-fully-built", "unsupported-key", "non-bash-step", "unsupported-checkout",
    "variable-group", "container-job", "services", "unknown-dependency",
    "dependency-cycle", "duplicate-name", "yaml-error", "empty",
    "connections-file", "unknown-job", "unknown-connection",
}
JOB_ID = re.compile(r"^[A-Za-z_][A-Za-z0-9_]*\.[A-Za-z_][A-Za-z0-9_]*$")  # interfaces section 5.1

def names(folder, suffix):
    if not os.path.isdir(folder):
        return []
    return sorted(f[: -len(suffix)] for f in os.listdir(folder) if f.endswith(suffix))

def files_under(*folders):
    for folder in folders:
        for dirpath, _, filenames in os.walk(folder):
            for f in sorted(filenames):
                yield os.path.join(dirpath, f).replace(os.sep, "/")

def text(path):
    with open(path, "rb") as fh:
        return fh.read().decode("utf-8", errors="replace")

pipelines = names(PIPES, ".full.yml")
expected = {}
for name in names(EXPECTED, ".expected.json"):
    path = f"{EXPECTED}/{name}.expected.json"
    try:
        with open(path, encoding="utf-8") as fh:
            expected[name] = json.load(fh)
    except (ValueError, OSError) as e:
        expected[name] = e

def exp(name):
    e = expected.get(name)
    return e if isinstance(e, dict) else {}

if rule == "pairs":  # acceptance 1, stress 1 and 5
    for name in pipelines:
        if name not in expected:
            bad(f"{PIPES}/{name}.full.yml has no {EXPECTED}/{name}.expected.json")
    for name, e in expected.items():
        where = f"{EXPECTED}/{name}.expected.json"
        inp = e.get("input") if isinstance(e, dict) else None
        if not isinstance(inp, str):
            bad(f"{where}: no input")
            continue
        if "\\" in inp:
            bad(f"{where}: input {inp!r} uses backslashes; use / (fixtures run on every host)")
        if inp != f"{PIPES}/{name}.full.yml":
            bad(f"{where}: input {inp!r} isn't {PIPES}/{name}.full.yml")
        if not os.path.isfile(inp.replace("\\", "/")):
            bad(f"{where}: input {inp!r} doesn't exist (an orphan expected file)")

elif rule == "schema":  # acceptance 2
    for name, e in expected.items():
        where = f"{EXPECTED}/{name}.expected.json"
        if isinstance(e, Exception):
            bad(f"{where}: not valid JSON: {e}")
            continue
        if not isinstance(e, dict):
            bad(f"{where}: not a JSON object")
            continue
        keys = set(e) - {"requires"}
        if keys != KEYS:
            bad(f"{where}: keys {sorted(keys)} aren't {sorted(KEYS)} (plus optional requires)")
        if "requires" in e and e["requires"] != ["connection"]:
            bad(f"{where}: requires must be [\"connection\"], not {e['requires']!r}")
        if e.get("mode") not in MODES:
            bad(f"{where}: mode {e.get('mode')!r} isn't one of {sorted(MODES)}")
        code = e.get("exitCode")
        if type(code) is not int or code not in EXIT_CODES:
            bad(f"{where}: exitCode {code!r} isn't one of {sorted(EXIT_CODES)} (interfaces section 4)")
        if e.get("result") not in RESULTS:
            bad(f"{where}: result {e.get('result')!r} isn't one of {sorted(RESULTS)}")
        if code == 0 and e.get("result") not in {"Succeeded", "SucceededWithIssues"}:
            bad(f"{where}: exitCode 0 needs result Succeeded or SucceededWithIssues (interfaces section 4)")
        if code == 1 and e.get("result") not in {"Failed", "Canceled"}:
            bad(f"{where}: exitCode 1 needs result Failed or Canceled (interfaces section 4)")
        for key in ("args", "errorCodes", "outputContains", "blocked"):
            v = e.get(key)
            if not isinstance(v, list) or not all(isinstance(x, str) for x in v):
                bad(f"{where}: {key} must be a list of strings")
        for c in e.get("errorCodes") or []:
            if c not in ERROR_CODES:
                bad(f"{where}: error code {c!r} isn't in interfaces section 5.2")
        jobs = e.get("jobs")
        if not isinstance(jobs, list):
            bad(f"{where}: jobs must be a list")
            jobs = []
        for j in jobs:
            if not isinstance(j, dict) or set(j) != {"id", "result"}:
                bad(f"{where}: each jobs entry is {{\"id\", \"result\"}}, not {j!r}")
            elif j["result"] not in RESULTS:
                bad(f"{where}: job {j['id']!r} result {j['result']!r} isn't one of {sorted(RESULTS)}")

elif rule == "rejected":  # acceptance 3
    for name, e in expected.items():
        where = f"{EXPECTED}/{name}.expected.json"
        if not isinstance(e, dict):
            continue
        if e.get("exitCode") == 3:
            if e.get("jobs") != []:
                bad(f"{where}: exitCode 3 (nothing ran) needs an empty jobs list")
            if not e.get("errorCodes"):
                bad(f"{where}: exitCode 3 needs at least one errorCodes entry")
        elif e.get("errorCodes") != []:
            bad(f"{where}: only exitCode 3 has errorCodes")

elif rule in ("unexpanded", "task"):  # acceptance 4 and 5
    if rule == "unexpanded":
        pattern, owner, codes = re.compile(r"template:|extends:|\$\{\{"), "synthetic-unexpanded", ["not-fully-built"]
    else:
        pattern, owner, codes = re.compile(r"^[ \t]*(-[ \t]+)?task:", re.M), "synthetic-task", ["non-bash-step"]
    for path in files_under("examples"):
        if pattern.search(text(path)) and path != f"{PIPES}/{owner}.full.yml":
            bad(f"{path}: holds {pattern.pattern!r}; only {PIPES}/{owner}.full.yml may")
    if exp(owner).get("errorCodes") != codes:
        bad(f"{EXPECTED}/{owner}.expected.json: errorCodes must be {codes}")

elif rule == "secrets":  # acceptance 6
    secret = re.compile(
        r"AKIA[0-9A-Z]{16}|-----BEGIN .*PRIVATE KEY-----"
        r"|(?i:\b(?:PAT|token)\b[^A-Za-z0-9\n]{0,4}[A-Za-z0-9]{52}\b)"
        r"|(?i:password:[ \t]*[^\s#])"
    )
    for path in files_under("examples", "tests/fixtures"):
        m = secret.search(text(path))
        if m:
            bad(f"{path}: looks like a secret ({m.group(0)[:12]}...); no secrets in fixtures")

elif rule == "synthetic":  # acceptance 7
    for case in sys.argv[3:]:
        if not os.path.isfile(f"{PIPES}/synthetic-{case}.full.yml"):
            bad(f"{PIPES}/synthetic-{case}.full.yml is missing")

elif rule == "lf":  # stress 2
    for path in files_under("examples", EXPECTED):
        if "\r" in text(path):
            bad(f"{path}: has CRLF line endings; fixtures stay LF")

elif rule == "jobids":  # stress 3
    for name, e in expected.items():
        for j in exp(name).get("jobs") or []:
            jid = j.get("id") if isinstance(j, dict) else None
            if not isinstance(jid, str) or not JOB_ID.match(jid):
                bad(f"{EXPECTED}/{name}.expected.json: job id {jid!r} isn't <stage>.<job> (interfaces section 5.1)")

elif rule == "blocked":  # stress 4
    entries = []
    if os.path.isfile("network/allowlist.txt"):
        for line in text("network/allowlist.txt").splitlines():
            line = line.split("#", 1)[0].strip().lower()
            if line:
                entries.append(line)
    for name in expected:
        for host in exp(name).get("blocked") or []:
            h = host.lower()
            for a in entries:
                if h == a or (a.startswith(".") and (h == a[1:] or h.endswith(a))):
                    bad(f"{EXPECTED}/{name}.expected.json: blocked host {host!r} is on network/allowlist.txt ({a}), so the case would pass for the wrong reason")

elif rule == "azure":  # acceptance 11
    import yaml
    path = f"{PIPES}/synthetic-azure-bash.full.yml"
    doc = yaml.safe_load(text(path))
    scripts = {"./examples/pipelines/scripts/azure-signin.sh", "./examples/pipelines/scripts/azure-list-groups.sh"}
    if not isinstance(doc, dict) or "stages" in doc or not isinstance(doc.get("jobs"), list):
        bad(f"{path}: needs top-level jobs and no stages")
        doc = {"jobs": []}
    jobs = doc["jobs"]
    if [j.get("job") for j in jobs] != ["Dev", "Prod"]:
        bad(f"{path}: jobs must be exactly Dev then Prod")
    for j in jobs:
        name = j.get("job")
        prefix, group = ("DEV_", "azure-sp-dev") if name == "Dev" else ("PROD_", "azure-sp-prod")
        deps = j.get("dependsOn")
        if name == "Prod" and deps not in ("Dev", ["Dev"]):
            bad(f"{path}: Prod must depend on Dev")
        if name == "Dev" and deps not in (None, [], ""):
            bad(f"{path}: Dev depends on nothing")
        variables = j.get("variables")
        if variables != [{"group": group}]:
            bad(f"{path}: job {name} must name only the variable group {group}")
        others = [p for p in ("DEV_", "PROD_") if p != prefix]
        if any(o in yaml.safe_dump(j) for o in others):
            bad(f"{path}: job {name} names another job's variables ({others[0]})")
        steps = j.get("steps") or []
        if not steps or steps[0] != {"checkout": "self"}:
            bad(f"{path}: job {name}'s first step must be checkout: self")
        for i, s in enumerate(steps[1:], 1):
            body = s.get("bash")
            if not isinstance(body, str) or body.strip() not in scripts or "\n" in body.strip():
                bad(f"{path}: job {name} step {i} must be one line calling azure-signin.sh or azure-list-groups.sh")
            want = {f"AZURE_{k}": f"$({prefix}AZURE_{k})" for k in ("TENANT_ID", "CLIENT_ID", "CLIENT_SECRET", "SUBSCRIPTION_ID")}
            if s.get("env") != want:
                bad(f"{path}: job {name} step {i} must map exactly {sorted(want)} from {prefix} variables through env:")
        if len(steps) != 3:
            bad(f"{path}: job {name} has checkout: self and two steps")
    e = exp("synthetic-azure-bash")
    if e.get("requires") != ["connection"] or e.get("exitCode") != 0 or e.get("result") != "Succeeded":
        bad(f"{EXPECTED}/synthetic-azure-bash.expected.json: requires [connection], exitCode 0, Succeeded")
    if e.get("jobs") != [{"id": "__default.Dev", "result": "Succeeded"}, {"id": "__default.Prod", "result": "Succeeded"}]:
        bad(f"{EXPECTED}/synthetic-azure-bash.expected.json: jobs __default.Dev and __default.Prod, both Succeeded")
    if any("=" in a for a in e.get("args") or []):
        bad(f"{EXPECTED}/synthetic-azure-bash.expected.json: args name no values")

else:
    bad(f"unknown rule {rule}")

for p in problems:
    print(p)
sys.exit(1 if problems else 0)
PY
}

# copy_fixtures: a throwaway repository holding the fixtures, for the stress
# cases to break.
copy_fixtures() {
  T="$(make_repo examples tests/fixtures/pipelines)"
}

@test "acceptance 1: every pipeline has an expected file, and every expected file names an existing input" {
  fixtures_check "$REPO_ROOT" pairs
  assert_success
  run find "$REPO_ROOT/examples/pipelines" -name '*.full.yml'
  assert_output --partial "synthetic-"
}

@test "acceptance 2: every expected file is valid JSON with the interfaces section 12 keys and a section 4 exit code" {
  fixtures_check "$REPO_ROOT" schema
  assert_success
  run find "$REPO_ROOT/tests/fixtures/pipelines" -name '*.expected.json'
  assert_output --partial "expected.json"
  copy_fixtures
  local f="$T/tests/fixtures/pipelines/synthetic-matrix.expected.json"
  sed_inplace 's#"exitCode": [0-9]*#"exitCode": 7#' "$f"
  fixtures_check "$T" schema
  assert_failure
  assert_output --partial "exitCode 7"
  printf '{"input": ' > "$f"
  fixtures_check "$T" schema
  assert_failure
  assert_output --partial "not valid JSON"
}

@test "acceptance 3: an exitCode 3 expected file has no jobs and some errorCodes; any other has no errorCodes" {
  fixtures_check "$REPO_ROOT" rejected
  assert_success
  copy_fixtures
  local f="$T/tests/fixtures/pipelines/synthetic-task.expected.json"
  sed_inplace 's#"jobs": \[\]#"jobs": [{"id": "__default.Job", "result": "Failed"}]#' "$f"
  fixtures_check "$T" rejected
  assert_failure
  assert_output --partial "empty jobs"
  sed_inplace 's#"errorCodes": \[\]#"errorCodes": ["yaml-error"]#' "$T/tests/fixtures/pipelines/synthetic-matrix.expected.json"
  fixtures_check "$T" rejected
  assert_output --partial "synthetic-matrix.expected.json: only exitCode 3"
}

@test "acceptance 4: only synthetic-unexpanded holds template:, extends: or \${{, and it expects not-fully-built" {
  fixtures_check "$REPO_ROOT" unexpanded
  assert_success
}

@test "acceptance 5: only synthetic-task holds a task: step, and it expects non-bash-step" {
  fixtures_check "$REPO_ROOT" task
  assert_success
}

@test "acceptance 6: no fixture or example matches the secret patterns" {
  fixtures_check "$REPO_ROOT" secrets
  assert_success
  copy_fixtures
  # Built from parts, so this file doesn't itself look like a secret.
  local leak kind=OPENSSH
  for leak in "AKIA$(printf 'A%.0s' {1..16})" "-----BEGIN $kind PRIVATE KEY-----" \
    "PAT: $(printf 'a%.0s' {1..52})" "token=$(printf 'b%.0s' {1..52})" "password: hunter2"; do
    printf '%s\n' "$leak" > "$T/examples/leak.txt"
    fixtures_check "$T" secrets
    assert_failure
    assert_output --partial "examples/leak.txt"
  done
  printf 'password:\n' > "$T/examples/leak.txt"
  fixtures_check "$T" secrets
  assert_success
}

@test "acceptance 7: each synthetic case listed in the spec's Scope exists" {
  fixtures_check "$REPO_ROOT" synthetic "${SYNTHETIC[@]}"
  assert_success
}

@test "acceptance 8: hello.sh and the pipeline scripts pass check-shell.sh and check-conventions.sh" {
  local f
  for f in "$REPO_ROOT/examples/hello.sh" "$REPO_ROOT"/examples/pipelines/scripts/*.sh; do
    assert_file_exists "$f"
    assert_file_executable "$f"
    run git -C "$REPO_ROOT" ls-files --error-unmatch "${f#"$REPO_ROOT"/}"
    assert_success
  done
  run bash "$REPO_ROOT/scripts/check-shell.sh"
  assert_success
  run bash "$REPO_ROOT/scripts/check-conventions.sh"
  assert_success
}

@test "acceptance 9: examples/steps.yml is a bare list of one-line bash: and script: calls to script files" {
  run python3 -P - "$REPO_ROOT" <<'PY'
import os, sys, yaml
os.chdir(sys.argv[1])
doc = yaml.safe_load(open("examples/steps.yml", encoding="utf-8"))
assert isinstance(doc, list) and doc, "not a non-empty list"
for i, step in enumerate(doc):
    kinds = [k for k in ("bash", "script") if k in step]
    assert len(kinds) == 1, f"step {i} is not one bash: or script: step"
    body = step[kinds[0]].strip()
    assert "\n" not in body, f"step {i} is more than one line"
    path = body.split()[0]
    assert path.startswith("./") and os.path.isfile(path), f"step {i} doesn't call a script file: {body}"
print("ok")
PY
  assert_success
  assert_output "ok"
  run bash "$REPO_ROOT/scripts/check-conventions.sh"
  assert_success
  refute_output --partial "examples/steps.yml"
}

@test "acceptance 10: examples/pipelines holds synthetic-azure-bash.full.yml" {
  assert_file_exists "$REPO_ROOT/examples/pipelines/synthetic-azure-bash.full.yml"
  assert_file_exists "$REPO_ROOT/tests/fixtures/pipelines/synthetic-azure-bash.expected.json"
}

@test "acceptance 11: synthetic-azure-bash has jobs Dev then Prod, each with its own group and env-mapped variables" {
  fixtures_check "$REPO_ROOT" azure
  assert_success
}

# A fake az that records its arguments in $AZ_LOG and prints nothing of them.
fake_az() {
  BIN="$BATS_TEST_TMPDIR/bin"
  mkdir -p "$BIN"
  export AZ_LOG="$BATS_TEST_TMPDIR/az.log"
  : > "$AZ_LOG"
  printf '#!/usr/bin/env bash\nprintf "%%s\\n" "$*" >> "$AZ_LOG"\necho "fake az ran"\n' > "$BIN/az"
  chmod +x "$BIN/az"
}

signin() {
  run env "$@" PATH="$BIN:$PATH" bash "$REPO_ROOT/examples/pipelines/scripts/azure-signin.sh"
}

@test "acceptance 12: azure-signin.sh names each missing variable and calls no az; with all four it signs in without printing the secret" {
  fake_az
  local secret="not-a-real-secret-4f9c"
  local all=(AZURE_TENANT_ID=tenant-1 AZURE_CLIENT_ID=client-1 "AZURE_CLIENT_SECRET=$secret" AZURE_SUBSCRIPTION_ID=sub-1)
  local v
  for v in AZURE_TENANT_ID AZURE_CLIENT_ID AZURE_CLIENT_SECRET AZURE_SUBSCRIPTION_ID; do
    signin "${all[@]}" "$v="
    assert_equal "$status" 1
    assert_output --partial "$v"
    signin -u "$v" "${all[@]/#$v=*/IGNORED=1}"
    assert_equal "$status" 1
    assert_output --partial "$v"
  done
  signin -u AZURE_TENANT_ID -u AZURE_CLIENT_ID -u AZURE_CLIENT_SECRET -u AZURE_SUBSCRIPTION_ID
  assert_equal "$status" 1
  for v in AZURE_TENANT_ID AZURE_CLIENT_ID AZURE_CLIENT_SECRET AZURE_SUBSCRIPTION_ID; do
    assert_output --partial "$v"
  done
  run cat "$AZ_LOG"
  assert_output ""

  signin "${all[@]}"
  assert_success
  refute_output --partial "$secret"
  run cat "$AZ_LOG"
  assert_line --index 0 --regexp '^login --service-principal '
  assert_line --index 0 --partial "client-1"
  assert_line --index 0 --partial "tenant-1"
  assert_line --index 1 "account set --subscription sub-1"
  assert_line --index 2 --regexp '^account show'
}

@test "acceptance 17: biome.json excludes examples/pipelines and tests/fixtures, and Biome still checks everything else" {
  T="$(make_repo scripts/check-lint.sh package.json biome.json .gitignore)"
  ln -s "$REPO_ROOT/node_modules" "$T/node_modules"
  git -C "$T" init -q
  mkdir -p "$T/examples/pipelines" "$T/tests/fixtures/runner-plan"
  printf 'steps:\n      -   bash:    ./examples/hello.sh\n' > "$T/examples/pipelines/ugly.full.yml"
  cp "$T/examples/pipelines/ugly.full.yml" "$T/tests/fixtures/runner-plan/ugly.yml"
  printf '{"a":1,\n"b":2}' > "$T/tests/fixtures/runner-plan/ugly.json"
  run bash "$T/scripts/check-lint.sh"
  assert_success
  cp "$T/examples/pipelines/ugly.full.yml" "$T/ugly.yml"
  run bash "$T/scripts/check-lint.sh"
  assert_failure
  assert_output --partial "ugly.yml"
  rm "$T/ugly.yml"
  printf '{"a":1,\n"b":2}' > "$T/examples/other.json"
  run bash "$T/scripts/check-lint.sh"
  assert_failure
  assert_output --partial "examples/other.json"
}

@test "stress 1: an expected file whose input uses backslashes fails" {
  copy_fixtures
  local f="$T/tests/fixtures/pipelines/synthetic-matrix.expected.json"
  sed_inplace 's#examples/pipelines/synthetic-matrix#examples\\\\pipelines\\\\synthetic-matrix#' "$f"
  run grep -F 'examples\\pipelines' "$f"
  assert_success
  fixtures_check "$T" pairs
  assert_failure
  assert_output --partial "backslashes"
}

@test "stress 2: an example with CRLF line endings fails" {
  copy_fixtures
  fixtures_check "$T" lf
  assert_success
  printf 'steps:\r\n- bash: ./examples/hello.sh\r\n' > "$T/examples/crlf.yml"
  fixtures_check "$T" lf
  assert_failure
  assert_output --partial "examples/crlf.yml"
  fixtures_check "$REPO_ROOT" lf
  assert_success
}

@test "stress 3: an expected job id that isn't <stage>.<job> fails" {
  fixtures_check "$REPO_ROOT" jobids
  assert_success
  copy_fixtures
  sed_inplace 's#"__default.Test_linux"#"Test linux"#' "$T/tests/fixtures/pipelines/synthetic-matrix.expected.json"
  fixtures_check "$T" jobids
  assert_failure
  assert_output --partial "Test linux"
}

@test "stress 4: an expected blocked host that is on the committed allowlist fails" {
  fixtures_check "$REPO_ROOT" blocked
  assert_success
  copy_fixtures
  run grep -F '"example.com"' "$T/tests/fixtures/pipelines/synthetic-blocked.expected.json"
  assert_success
  mkdir -p "$T/network"
  printf '# test allowlist\ngithub.com\n' > "$T/network/allowlist.txt"
  fixtures_check "$T" blocked
  assert_success
  printf '# test allowlist\n.example.com\n' > "$T/network/allowlist.txt"
  fixtures_check "$T" blocked
  assert_failure
  assert_output --partial "example.com"
  printf 'example.com\n' > "$T/network/allowlist.txt"
  fixtures_check "$T" blocked
  assert_failure
}

@test "stress 5: an orphan expected file with no input fails" {
  copy_fixtures
  rm "$T/examples/pipelines/synthetic-matrix.full.yml"
  fixtures_check "$T" pairs
  assert_failure
  assert_output --partial "synthetic-matrix"
  assert_output --partial "orphan"
}
