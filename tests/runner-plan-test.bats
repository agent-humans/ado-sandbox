#!/usr/bin/env bats
# Requirement: docs/specs/runner-plan.md (Acceptance 1-34, Stress 1-13), built
# against docs/specs/interfaces.md §4, §5 and §13.2; AGENTS.md hard
# requirements 5 and 6; decisions 0011, 0012, 0039, 0048, 0049, 0050, 0056,
# 0059. Each test is named after its spec item. Tests run on the host with
# `python3 bin/run-pipeline.py <mode> --plan <fixture>` (decision 0050).
# Covers: bin/run-pipeline.py bin/orchestrator/__init__.py bin/orchestrator/load.py bin/orchestrator/validate.py bin/orchestrator/plan.py

bats_require_minimum_version 1.5.0

setup() {
  load helpers/common
  RP="$REPO_ROOT/bin/run-pipeline.py"
  FX="$REPO_ROOT/tests/fixtures/runner-plan"
  CONN="$BATS_TEST_TMPDIR/connections"
  mkdir -p "$CONN"
  export CI_SANDBOX_CONNECTIONS_DIR="$CONN"
}

teardown() {
  # Unreadable files left by a test would stop bats removing its temp folder.
  chmod -R u+rwX "$BATS_TEST_TMPDIR" 2>/dev/null || true
}

# rp <args...>: runs the runner, with stdout in $output and stderr in $stderr.
rp() { run --separate-stderr python3 "$RP" "$@"; }

# q <python expression over d>: evaluates it against the plan JSON in $output
# and prints the result (strings bare, everything else as JSON).
q() {
  python3 -c '
import json, sys
d = json.loads(sys.argv[2])
r = eval(sys.argv[1])
print(r if isinstance(r, str) else json.dumps(r, ensure_ascii=False))
' "$1" "$output"
}

# codes: the plan's error codes, as a JSON list.
codes() { q '[e["code"] for e in d["errors"]]'; }

# conn <name>...: creates connection files in the test's connections folder.
conn() {
  local n
  for n in "$@"; do
    printf 'TENANT_ID=00000000-0000-0000-0000-000000000000\n' > "$CONN/$n.env"
  done
}

# mapping <content>: writes a mapping file (printf format) and prints its path.
mapping() {
  # shellcheck disable=SC2059 # the content is a printf format on purpose
  printf "$1" > "$BATS_TEST_TMPDIR/map.txt"
  printf '%s' "$BATS_TEST_TMPDIR/map.txt"
}

# yml <name> <content>: writes a temporary YAML file and prints its path.
yml() {
  printf '%s' "$2" > "$BATS_TEST_TMPDIR/$1"
  printf '%s' "$BATS_TEST_TMPDIR/$1"
}

# guarded <args...>: runs the runner with a Python audit hook that fails on any
# network connection, subprocess or exec, and on opening any file in the
# connections folder.
guarded() {
  cat > "$BATS_TEST_TMPDIR/guard.py" <<'PY'
import os, runpy, sys
conn = os.environ["CI_SANDBOX_CONNECTIONS_DIR"]
banned = ("socket.connect", "socket.bind", "socket.getaddrinfo", "subprocess.Popen",
          "os.system", "os.exec", "os.posix_spawn", "os.spawn", "os.fork", "os.forkpty")
def hook(event, args):
    if event.startswith(banned):
        print(f"GUARD: {event}", file=sys.stderr)
        os._exit(99)
    if event == "open" and isinstance(args[0], str) and os.path.abspath(args[0]).startswith(conn + os.sep):
        print(f"GUARD: opened {args[0]}", file=sys.stderr)
        os._exit(98)
sys.addaudithook(hook)
script = sys.argv[1]
sys.argv = sys.argv[1:]
runpy.run_path(script, run_name="__main__")
PY
  run --separate-stderr python3 "$BATS_TEST_TMPDIR/guard.py" "$RP" "$@"
}

# ---------------------------------------------------------------- Acceptance

@test "A1: a steps file with two bash steps plans one stage __default, one job __default.Job, two steps, valid, exit 0" {
  rp steps --plan "$FX/a01-two-bash-steps.yml"
  assert_success
  assert_equal "$(q 'd["valid"]')" "true"
  assert_equal "$(q 'd["mode"]')" "steps"
  assert_equal "$(q '[s["id"] for s in d["stages"]]')" '["__default"]'
  assert_equal "$(q '[j["id"] for s in d["stages"] for j in s["jobs"]]')" '["__default.Job"]'
  assert_equal "$(q 'd["stages"][0]["jobs"][0]["name"]')" "Job"
  assert_equal "$(q '[(st["index"], st["kind"], st["displayName"]) for st in d["stages"][0]["jobs"][0]["steps"]]')" '[[0, "bash", "First"], [1, "bash", "Second"]]'
  assert_equal "$(q 'd["stages"][0]["jobs"][0]["steps"][0]["script"]')" "./tests/fixtures/runner-plan/scripts/ok.sh one"
}

@test "A2: a document with a top-level steps key is accepted in steps mode" {
  rp steps --plan "$FX/a02-steps-key.yml"
  assert_success
  assert_equal "$(q 'len(d["stages"][0]["jobs"][0]["steps"])')" "2"
}

@test "A3: script mode plans one job with one bash step whose filePath is the script and arguments the extra arguments" {
  rp script --plan "$FX/scripts/ok.sh" one "two words" --plan
  assert_success
  assert_equal "$(q 'd["mode"]')" "script"
  assert_equal "$(q '[j["id"] for s in d["stages"] for j in s["jobs"]]')" '["__default.Job"]'
  assert_equal "$(q 'len(d["stages"][0]["jobs"][0]["steps"])')" "1"
  assert_equal "$(q 'd["stages"][0]["jobs"][0]["steps"][0]["kind"]')" "bash"
  assert_equal "$(q 'd["stages"][0]["jobs"][0]["steps"][0]["filePath"]')" "$FX/scripts/ok.sh"
  assert_equal "$(q 'd["stages"][0]["jobs"][0]["steps"][0]["arguments"]')" '["one", "two words", "--plan"]'
  assert_equal "$(q 'd["stages"][0]["jobs"][0]["steps"][0]["script"]')" "null"
}

@test "A4: a script step is planned as kind bash" {
  rp steps --plan "$FX/a04-script-step.yml"
  assert_success
  assert_equal "$(q 'd["stages"][0]["jobs"][0]["steps"][0]["kind"]')" "bash"
  assert_equal "$(q 'd["stages"][0]["jobs"][0]["steps"][0]["script"]')" "./tests/fixtures/runner-plan/scripts/ok.sh cmd"
}

@test "A5: HR6 task steps, Bash@3 and CmdLine@2 included, give non-bash-step naming stage, job, step index and display name, exit 3" {
  rp pipeline --plan "$FX/a05-task-steps.full.yml"
  assert_failure 3
  assert_equal "$(q 'd["valid"]')" "false"
  assert_equal "$(codes)" '["non-bash-step", "non-bash-step", "non-bash-step"]'
  assert_equal "$(q '[(e["stage"], e["job"], e["step"], e["displayName"], e["key"]) for e in d["errors"]]')" \
    '[["Build", "Compile", 1, "Bash task", "task"], ["Build", "Compile", 2, "CmdLine task", "task"], ["Build", "Compile", 3, "PublishBuildArtifacts@1", "task"]]'
  assert_equal "$(q 'd["errors"][0]["path"]')" "stages[0].jobs[0].steps[1]"
  assert_equal "$(q '"Bash@3" in d["errors"][0]["message"] and "Bash task" in d["errors"][0]["message"]')" "true"
}

@test "A6: HR6 publish, download, getPackage, pwsh, powershell and step-level template each give non-bash-step" {
  rp steps --plan "$FX/a06-rejected-steps.yml"
  assert_failure 3
  assert_equal "$(q '[e["key"] for e in d["errors"] if e["code"] == "non-bash-step"]')" \
    '["publish", "download", "getPackage", "pwsh", "powershell", "template"]'
}

@test "A7: HR6 three rejected steps in different jobs are all listed" {
  rp pipeline --plan "$FX/a07-three-rejected.full.yml"
  assert_failure 3
  assert_equal "$(q '[(e["code"], e["stage"], e["job"], e["displayName"]) for e in d["errors"]]')" \
    '[["non-bash-step", "Build", "One", "First task"], ["non-bash-step", "Build", "Two", "Publish it"], ["non-bash-step", "Test", "Three", "Pwsh step"]]'
}

@test "A8: template, extends or \${{ anywhere gives not-fully-built, with how to download the full YAML" {
  local f
  for f in a08-template a08-extends a08-expression; do
    rp pipeline --plan "$FX/$f.full.yml"
    assert_failure 3
    assert_equal "$(q '"not-fully-built" in [e["code"] for e in d["errors"]]')" "true"
    assert_equal "$(q 'all("Download full YAML" in e["message"] and "finalYaml" in e["message"] for e in d["errors"] if e["code"] == "not-fully-built")')" "true"
  done
  rp pipeline --plan "$FX/a08-template.full.yml"
  assert_equal "$(q '[e["path"] for e in d["errors"] if e["code"] == "not-fully-built"]')" '["stages[0].template"]'
  rp pipeline --plan "$FX/a08-extends.full.yml"
  assert_equal "$(q '"extends" in [e["path"] for e in d["errors"] if e["code"] == "not-fully-built"]')" "true"
  rp pipeline --plan "$FX/a08-expression.full.yml"
  assert_equal "$(q '[e["path"] for e in d["errors"] if e["code"] == "not-fully-built"]')" '["jobs[0].displayName"]'
}

@test "A9: an unknown key gives unsupported-key naming the key and its path" {
  rp pipeline --plan "$FX/a09-unknown-key.full.yml"
  assert_failure 3
  assert_equal "$(q '[(e["code"], e["key"], e["path"]) for e in d["errors"]]')" '[["unsupported-key", "frobnicate", "stages[0].jobs[0].frobnicate"]]'
  assert_equal "$(q '"frobnicate" in d["errors"][0]["message"] and "stages[0].jobs[0].frobnicate" in d["errors"][0]["message"]')" "true"
}

@test "A10: checkout self and none are planned as checkout steps; checkout of another repository gives unsupported-checkout" {
  rp pipeline --plan "$FX/a10-checkout.full.yml"
  assert_success
  assert_equal "$(q '[(j["steps"][0]["kind"], j["steps"][0]["repository"]) for j in d["stages"][0]["jobs"]]')" '[["checkout", "self"], ["checkout", "none"]]'
  rp pipeline --plan "$FX/a10-checkout-other.full.yml"
  assert_failure 3
  assert_equal "$(q '[(e["code"], e["step"], e["displayName"]) for e in d["errors"]]')" '[["unsupported-checkout", 0, "Tools repo"]]'
}

@test "A11: ADO-only keys at pipeline and job level are accepted with warnings; elsewhere they and other unsupported keys are errors" {
  rp pipeline --plan "$FX/a11-ado-only-keys.full.yml"
  assert_success
  assert_equal "$(q 'd["valid"]')" "true"
  assert_equal "$(q 'd["errors"]')" "[]"
  assert_equal "$(q 'sorted(set(w["code"] for w in d["warnings"]))')" '["ado-only-key"]'
  assert_equal "$(q '[w["path"] for w in d["warnings"]]')" \
    '["trigger", "pr", "schedules", "pool", "resources.pipelines", "lockBehavior", "stages[0].jobs[0].pool", "stages[0].jobs[0].workspace", "stages[0].jobs[0].uses", "stages[0].jobs[0].templateContext", "stages[0].jobs[0].cancelTimeoutInMinutes", "stages[0].jobs[1].pool", "stages[1].jobs[0].pool", "stages[1].jobs[0].workspace", "stages[1].jobs[0].uses", "stages[1].jobs[0].templateContext", "stages[1].jobs[0].cancelTimeoutInMinutes"]'
  rp pipeline --plan "$FX/a11-misplaced.full.yml"
  assert_failure 3
  assert_equal "$(q 'sorted((e["code"], e["path"]) for e in d["errors"])')" '[["unsupported-key", "resources.repositories"], ["unsupported-key", "stages[0].pool"]]'
  assert_equal "$(q 'd["warnings"]')" "[]"
}

@test "A12: container: gives container-job, services: gives services, and a used resources.containers entry gives container-job naming resources.containers" {
  rp pipeline --plan "$FX/a12-container.full.yml"
  assert_failure 3
  assert_equal "$(q '[(e["code"], e["path"]) for e in d["errors"]]')" '[["container-job", "jobs[0].container"]]'
  rp pipeline --plan "$FX/a12-services.full.yml"
  assert_failure 3
  assert_equal "$(q '[(e["code"], e["path"]) for e in d["errors"]]')" '[["services", "jobs[0].services"]]'
  rp pipeline --plan "$FX/a12-resources-containers.full.yml"
  assert_failure 3
  assert_equal "$(q 'sorted(set(e["code"] for e in d["errors"]))')" '["container-job"]'
  assert_equal "$(q 'any("resources.containers" in e["message"] for e in d["errors"])')" "true"
}

@test "A13: a variable group with no --var or --var-file value gives variable-group; with values given it is valid" {
  rp pipeline --plan "$FX/a13-group.full.yml"
  assert_failure 3
  assert_equal "$(q '[(e["code"], e["path"]) for e in d["errors"]]')" '[["variable-group", "variables[1]"]]'
  assert_equal "$(q '"azure-sp-dev" in d["errors"][0]["message"]')" "true"
  rp pipeline --var DEV_AZURE_TENANT_ID=x --plan "$FX/a13-group.full.yml"
  assert_success
  assert_equal "$(q 'd["variables"]')" '{"Configuration": "Release"}'
  printf 'DEV_AZURE_TENANT_ID: x\n' > "$BATS_TEST_TMPDIR/vars.yml"
  rp pipeline --var-file "$BATS_TEST_TMPDIR/vars.yml" --plan "$FX/a13-group.full.yml"
  assert_success
}

@test "A14: stages and jobs are ordered by dependsOn, ties in document order" {
  rp pipeline --plan "$FX/a14-order.full.yml"
  assert_success
  assert_equal "$(q '[s["id"] for s in d["stages"]]')" '["Build", "Test", "Deploy"]'
  assert_equal "$(q '[j["id"] for j in d["stages"][0]["jobs"]]')" '["Build.Compile", "Build.Package", "Build.Lint"]'
  assert_equal "$(q 'd["stages"][2]["dependsOn"]')" '["Test", "Build"]'
  assert_equal "$(q 'd["stages"][0]["jobs"][1]["dependsOn"]')" '["Build.Compile"]'
}

@test "A15: a missing dependsOn gives unknown-dependency, a cycle dependency-cycle, a repeated name duplicate-name" {
  rp pipeline --plan "$FX/a15-unknown-dependency.full.yml"
  assert_failure 3
  assert_equal "$(codes)" '["unknown-dependency", "unknown-dependency"]'
  assert_equal "$(q 'all(any(n in e["message"] for n in ("Generate", "Bild")) for e in d["errors"])')" "true"
  rp pipeline --plan "$FX/a15-cycle.full.yml"
  assert_failure 3
  assert_equal "$(codes)" '["dependency-cycle"]'
  rp pipeline --plan "$FX/a15-duplicate.full.yml"
  assert_failure 3
  assert_equal "$(codes)" '["duplicate-name", "duplicate-name"]'
}

@test "A16: a matrix with linux and mac becomes <stage>.<job>_linux and _mac with their variables; dependsOn the original name depends on both" {
  rp pipeline --plan "$FX/a16-matrix.full.yml"
  assert_success
  assert_equal "$(q '[(j["id"], j["name"], j["matrixEntry"], j["variables"]) for j in d["stages"][0]["jobs"]]')" \
    '[["Build.Test_linux", "Test", "linux", {"shared": "both", "os": "linux"}], ["Build.Test_mac", "Test", "mac", {"shared": "both", "os": "mac"}], ["Build.Report", "Report", null, {}]]'
  assert_equal "$(q 'd["stages"][0]["jobs"][2]["dependsOn"]')" '["Build.Test_linux", "Build.Test_mac"]'
}

@test "A17: parallel: 3 becomes three jobs with parallelIndex 1, 2, 3" {
  rp pipeline --plan "$FX/a17-parallel.full.yml"
  assert_success
  assert_equal "$(q '[(j["id"], j["parallelIndex"]) for j in d["stages"][0]["jobs"]]')" '[["Build.Shard_1", 1], ["Build.Shard_2", 2], ["Build.Shard_3", 3]]'
}

@test "A18: a runOnce deployment job is kind deployment with hook steps flattened in order; other strategies give unsupported-key" {
  rp pipeline --plan "$FX/a18-deployment.full.yml"
  assert_success
  assert_equal "$(q 'd["stages"][0]["jobs"][0]["kind"]')" "deployment"
  assert_equal "$(q 'd["stages"][0]["jobs"][0]["environment"]')" "dev"
  assert_equal "$(q '[(s["index"], s["displayName"]) for s in d["stages"][0]["jobs"][0]["steps"]]')" \
    '[[0, "preDeploy"], [1, "deploy"], [2, "routeTraffic"], [3, "postRouteTraffic"], [4, "on-success"], [5, "on-failure"]]'
  assert_equal "$(q '[s["condition"] for s in d["stages"][0]["jobs"][0]["steps"]][4:]')" '["succeeded()", "failed()"]'
  rp pipeline --plan "$FX/a18-deployment-rolling.full.yml"
  assert_failure 3
  assert_equal "$(q '[(e["code"], e["key"]) for e in d["errors"]]')" '[["unsupported-key", "rolling"]]'
}

@test "A19: omitted step and job properties get the interfaces 5.1 defaults" {
  rp pipeline --plan "$FX/a19-defaults.full.yml"
  assert_success
  assert_equal "$(q '{k: d["stages"][0][k] for k in ("displayName", "dependsOn", "condition", "variables")}')" \
    '{"displayName": "Build", "dependsOn": [], "condition": "succeeded()", "variables": {}}'
  assert_equal "$(q '{k: v for k, v in d["stages"][0]["jobs"][0].items() if k != "steps"}')" \
    '{"id": "Build.Compile", "name": "Compile", "stage": "Build", "displayName": "Compile", "kind": "job", "environment": null, "matrixEntry": null, "parallelIndex": null, "dependsOn": [], "condition": "succeeded()", "variables": {}, "timeoutInMinutes": 60, "continueOnError": false, "connection": null}'
  assert_equal "$(q 'd["stages"][0]["jobs"][0]["steps"][0]')" \
    '{"index": 0, "kind": "bash", "name": null, "displayName": "Bash", "script": "./tests/fixtures/runner-plan/scripts/ok.sh", "filePath": null, "arguments": [], "env": {}, "workingDirectory": null, "condition": "succeeded()", "continueOnError": false, "enabled": true, "timeoutInMinutes": 0}'
  assert_equal "$(q 'd["schemaVersion"]')" "1"
  assert_equal "$(q 'd["source"]')" "$FX/a19-defaults.full.yml"
}

@test "A20: with --plan, stdout is only JSON and it parses" {
  rp pipeline --plan "$FX/a11-ado-only-keys.full.yml"
  assert_success
  run python3 -c 'import json, sys; json.loads(sys.argv[1]); print("parsed")' "$output"
  assert_output "parsed"
  rp pipeline --plan "$FX/a05-task-steps.full.yml"
  run python3 -c 'import json, sys; json.loads(sys.argv[1]); print("parsed")' "$output"
  assert_output "parsed"
}

@test "A21: without --plan, a valid input prints the text plan, then dispatches to orchestrator.pipeline.run" {
  local T
  T="$(make_repo bin)"
  cat > "$T/bin/orchestrator/pipeline.py" <<'PY'
def run(plan, options):
    print("DISPATCHED", plan["valid"], [j["id"] for s in plan["stages"] for j in s["jobs"]])
    return 0
PY
  run --separate-stderr python3 "$T/bin/run-pipeline.py" pipeline "$FX/a16-matrix.full.yml"
  assert_success
  assert_equal "${lines[0]}" "==> Plan (pipeline: a16-matrix.full.yml)"
  assert_equal "${lines[1]}" "  Stage Build"
  assert_equal "${lines[2]}" "    Job Test_linux          1 step  (matrix: linux)"
  assert_equal "${lines[3]}" "    Job Test_mac            1 step  (matrix: mac)"
  assert_equal "${lines[4]}" "    Job Report              1 step"
  assert_equal "${lines[5]}" "DISPATCHED True ['Build.Test_linux', 'Build.Test_mac', 'Build.Report']"
}

@test "A21: without --plan, when execution isn't built yet, it prints the text plan and exits 4" {
  local T
  T="$(make_repo bin)"
  rm -f "$T/bin/orchestrator/pipeline.py"
  run --separate-stderr python3 "$T/bin/run-pipeline.py" steps "$FX/a01-two-bash-steps.yml"
  assert_failure 4
  assert_equal "${lines[0]}" "==> Plan (steps: a01-two-bash-steps.yml)"
  assert_equal "${lines[1]}" "  Stage __default"
  assert_equal "${lines[2]}" "    Job Job                 2 steps"
  assert_equal "$stderr" "run-pipeline: execution isn't built yet"
}

@test "A22: a missing input file, an unknown mode or a bad --var exits 2 with run-pipeline: on stderr and no JSON" {
  rp pipeline --plan "$FX/does-not-exist.yml"
  assert_failure 2
  assert_equal "$output" ""
  [[ "$stderr" == run-pipeline:* ]]
  rp frobnicate --plan "$FX/a01-two-bash-steps.yml"
  assert_failure 2
  assert_equal "$output" ""
  [[ "$stderr" == run-pipeline:* ]]
  rp steps --var NOEQUALS --plan "$FX/a01-two-bash-steps.yml"
  assert_failure 2
  assert_equal "$output" ""
  [[ "$stderr" == run-pipeline:* ]]
}

@test "A23: --plan opens no network connection and runs no subprocess, with a PATH holding only python3" {
  local py bin
  py="$(python3 -c 'import sys; print(sys.executable)')"
  bin="$BATS_TEST_TMPDIR/onlypy"
  mkdir -p "$bin"
  ln -s "$py" "$bin/python3"
  run --separate-stderr env -i PATH="$bin" HOME="$HOME" CI_SANDBOX_CONNECTIONS_DIR="$CONN" "$bin/python3" "$RP" pipeline --plan "$FX/a16-matrix.full.yml"
  assert_success
  assert_equal "$(q 'd["valid"]')" "true"
  conn dev
  guarded pipeline --plan --connections "$(mapping 'Build.Report=dev\n')" "$FX/a16-matrix.full.yml"
  assert_success
  guarded script --plan "$FX/scripts/ok.sh" a
  assert_success
  guarded pipeline --plan "$FX/a05-task-steps.full.yml"
  assert_failure 3
}

@test "A24: without --connections every connection is null; with Build.Compile=dev only Build.Compile has dev" {
  rp pipeline --plan "$FX/connections.full.yml"
  assert_success
  assert_equal "$(q 'sorted(set(j["connection"] is None for s in d["stages"] for j in s["jobs"]))')" '[true]'
  conn dev
  rp pipeline --connections "$(mapping 'Build.Compile=dev\n')" --plan "$FX/connections.full.yml"
  assert_success
  assert_equal "$(q '{j["id"]: j["connection"] for s in d["stages"] for j in s["jobs"]}')" \
    '{"Build.Compile": "dev", "Build.Test_linux": null, "Build.Test_mac": null, "Build.Shard_1": null, "Build.Shard_2": null, "Deploy.Dev": null}'
}

@test "A25: an original-name key maps every matrix or parallel copy; a key naming one copy wins, whichever comes first" {
  conn dev mac
  local m
  for m in 'Build.Test=dev\nBuild.Test_mac=mac\nBuild.Shard=dev\n' 'Build.Test_mac=mac\nBuild.Test=dev\nBuild.Shard=dev\n'; do
    rp pipeline --connections "$(mapping "$m")" --plan "$FX/connections.full.yml"
    assert_success
    assert_equal "$(q '{j["id"]: j["connection"] for s in d["stages"] for j in s["jobs"]}')" \
      '{"Build.Compile": null, "Build.Test_linux": "dev", "Build.Test_mac": "mac", "Build.Shard_1": "dev", "Build.Shard_2": "dev", "Deploy.Dev": null}'
  done
}

@test "A26: in steps and script modes the key __default.Job maps the one job" {
  conn dev
  rp steps --connections "$(mapping '__default.Job=dev\n')" --plan "$FX/a01-two-bash-steps.yml"
  assert_success
  assert_equal "$(q 'd["stages"][0]["jobs"][0]["connection"]')" "dev"
  rp script --connections "$(mapping '__default.Job=dev\n')" --plan "$FX/scripts/ok.sh"
  assert_success
  assert_equal "$(q 'd["stages"][0]["jobs"][0]["connection"]')" "dev"
}

@test "A27: a key matching no planned job gives unknown-job listing the planned ids; case differs means no match" {
  conn dev
  rp pipeline --connections "$(mapping 'build.compile=dev\n')" --plan "$FX/connections.full.yml"
  assert_failure 3
  assert_equal "$(codes)" '["unknown-job"]'
  assert_equal "$(q 'd["errors"][0]["key"]')" "build.compile"
  assert_equal "$(q 'all(i in d["errors"][0]["message"] for i in ("build.compile", "Build.Compile", "Build.Test_mac", "Deploy.Dev"))')" "true"
}

@test "A28: a value with no <name>.env gives unknown-connection naming the job and connection and listing the connections there" {
  conn dev prod
  rp pipeline --connections "$(mapping 'Build.Compile=missing\n')" --plan "$FX/connections.full.yml"
  assert_failure 3
  assert_equal "$(codes)" '["unknown-connection"]'
  assert_equal "$(q 'd["errors"][0]["job"]')" "Build.Compile"
  assert_equal "$(q 'all(i in d["errors"][0]["message"] for i in ("Build.Compile", "missing", "dev", "prod"))')" "true"
}

@test "A29: a line with no =, an empty key or value, an invalid connection name, or a repeated key gives connections-file naming the line" {
  conn dev
  rp pipeline --connections "$(mapping 'Build.Compile=dev\nno-equals-sign\n=dev\nDeploy.Dev=\nBuild.Shard=-bad\nBuild.Compile=dev\n')" --plan "$FX/connections.full.yml"
  assert_failure 3
  assert_equal "$(codes)" '["connections-file", "connections-file", "connections-file", "connections-file", "connections-file"]'
  # The first "line N" in each message is the line it reports.
  assert_equal "$(q '[int(__import__("re").search(r"line (\d+)", e["message"]).group(1)) for e in d["errors"]]')" '[2, 3, 4, 5, 6]'
}

@test "A30: mapping errors are collected with other errors, valid false, exit 3; a missing or unreadable mapping file exits 2" {
  conn dev
  rp pipeline --connections "$(mapping 'Nope.Job=dev\n')" --plan "$FX/a15-cycle.full.yml"
  assert_failure 3
  assert_equal "$(q 'd["valid"]')" "false"
  assert_equal "$(q 'sorted(e["code"] for e in d["errors"])')" '["dependency-cycle", "unknown-job"]'
  rp pipeline --connections "$BATS_TEST_TMPDIR/no-such-map.txt" --plan "$FX/connections.full.yml"
  assert_failure 2
  assert_equal "$output" ""
  [[ "$stderr" == run-pipeline:* ]]
  chmod 000 "$(mapping 'Build.Compile=dev\n')"
  rp pipeline --connections "$BATS_TEST_TMPDIR/map.txt" --plan "$FX/connections.full.yml"
  assert_failure 2
  assert_equal "$output" ""
  [[ "$stderr" == run-pipeline:* ]]
}

@test "A31: nothing read from a connection file reaches the plan, the text plan or stderr; --plan opens no connection file" {
  local T m
  printf 'CLIENT_SECRET=sentinel-value-from-connection-file\n' > "$CONN/dev.env"
  printf 'CLIENT_SECRET=sentinel-value-from-connection-file\n' > "$CONN/other.env"
  chmod 000 "$CONN/dev.env" "$CONN/other.env"
  m="$(mapping 'Build.Compile=dev\nBuild.Test=missing\n')"
  guarded pipeline --connections "$m" --plan "$FX/connections.full.yml"
  assert_failure 3
  assert_equal "$(codes)" '["unknown-connection"]'
  refute_output --partial "sentinel"
  [[ "$stderr" != *sentinel* ]]
  m="$(mapping 'Build.Compile=dev\n')"
  guarded pipeline --connections "$m" --plan "$FX/connections.full.yml"
  assert_success
  assert_equal "$(q 'd["stages"][0]["jobs"][0]["connection"]')" "dev"
  T="$(make_repo bin)"
  rm -f "$T/bin/orchestrator/pipeline.py"
  run --separate-stderr python3 "$T/bin/run-pipeline.py" pipeline --connections "$m" "$FX/connections.full.yml"
  assert_failure 4
  refute_output --partial "sentinel"
  [[ "$stderr" != *sentinel* ]]
}

@test "A32: each pipeline-level ADO-only key gives one warning, a job-level pool on two jobs gives two, in document order" {
  rp pipeline --plan "$FX/a11-ado-only-keys.full.yml"
  assert_success
  assert_equal "$(q '[w["key"] for w in d["warnings"]][:6]')" '["trigger", "pr", "schedules", "pool", "resources.pipelines", "lockBehavior"]'
  assert_equal "$(q '[w["path"] for w in d["warnings"] if w["key"] == "pool" and w["path"].startswith("stages[0]")]')" \
    '["stages[0].jobs[0].pool", "stages[0].jobs[1].pool"]'
  assert_equal "$(q 'd["warnings"][6]["message"]')" \
    "'pool' at stages[0].jobs[0].pool is accepted but has no effect here: it only says where or when ADO runs the pipeline"
  rp pipeline --plan "$(yml late-pool.yml $'jobs:\n  - job: A\n    pool: x\n    steps:\n      - bash: ./tests/fixtures/runner-plan/scripts/ok.sh\ntrigger: none\n')"
  assert_success
  assert_equal "$(q '[w["path"] for w in d["warnings"]]')" '["jobs[0].pool", "trigger"]'
}

@test "A33: the text plan prints one [warning] line per warning before the first stage; with --plan each goes to stderr" {
  local T n
  T="$(make_repo bin)"
  rm -f "$T/bin/orchestrator/pipeline.py"
  run --separate-stderr python3 "$T/bin/run-pipeline.py" pipeline "$FX/a11-ado-only-keys.full.yml"
  assert_failure 4
  assert_equal "${lines[0]}" "==> Plan (pipeline: a11-ado-only-keys.full.yml)"
  assert_equal "${lines[1]}" "  [warning] 'trigger' at trigger is accepted but has no effect here: it only says where or when ADO runs the pipeline"
  for n in $(seq 1 17); do [[ "${lines[$n]}" == "  [warning] "* ]]; done
  assert_equal "${lines[18]}" "  Stage Build"
  rp pipeline --plan "$FX/a11-ado-only-keys.full.yml"
  assert_success
  assert_equal "$(grep -c '^run-pipeline: warning: ' <<< "$stderr")" "17"
  [[ "$stderr" == *"run-pipeline: warning: 'lockBehavior' at lockBehavior is accepted"* ]]
}

@test "A34: warnings never change valid or the exit code" {
  rp pipeline --plan "$FX/s13-real-shaped.full.yml"
  assert_success
  assert_equal "$(q 'd["valid"]')" "true"
  rp pipeline --plan "$(yml warn-and-error.yml $'trigger: none\nsteps:\n  - task: Bash@3\n')"
  assert_failure 3
  assert_equal "$(q '[w["key"] for w in d["warnings"]]')" '["trigger"]'
  assert_equal "$(codes)" '["non-bash-step"]'
}

# -------------------------------------------------------------- Stress cases

@test "S1: invalid YAML gives yaml-error with the line number, exit 3" {
  rp pipeline --plan "$FX/s01-invalid-yaml.full.yml"
  assert_failure 3
  assert_equal "$(codes)" '["yaml-error"]'
  assert_equal "$(q '"line 5" in d["errors"][0]["message"]')" "true"
}

@test "S2: an empty file, or one with no steps, gives empty" {
  rp steps --plan "$FX/s02-empty.yml"
  assert_failure 3
  assert_equal "$(codes)" '["empty"]'
  rp pipeline --plan "$FX/s02-empty.yml"
  assert_failure 3
  assert_equal "$(codes)" '["empty"]'
  rp pipeline --plan "$FX/s02-no-steps.full.yml"
  assert_failure 3
  assert_equal "$(codes)" '["empty"]'
  rp pipeline --plan "$FX/s02-job-no-steps.full.yml"
  assert_failure 3
  assert_equal "$(codes)" '["empty"]'
}

@test "S3: \${{ inside a quoted string or a step body still gives not-fully-built" {
  rp steps --plan "$FX/s03-expression-quoted.yml"
  assert_failure 3
  assert_equal "$(q '[(e["code"], e["path"]) for e in d["errors"]]')" '[["not-fully-built", "steps[0].displayName"], ["not-fully-built", "steps[1].bash"]]'
}

@test "S4: a step whose only key is unknown is a non-bash-step naming the key" {
  rp steps --plan "$FX/s04-unknown-step.yml"
  assert_failure 3
  assert_equal "$(q '[(e["code"], e["key"]) for e in d["errors"]]')" '[["non-bash-step", "foo"]]'
  assert_equal "$(q '"foo" in d["errors"][0]["message"]')" "true"
}

@test "S5: a pipeline of 200 jobs plans in under 2 seconds" {
  local f="$BATS_TEST_TMPDIR/big.yml" i start end
  {
    printf 'jobs:\n'
    for i in $(seq 1 200); do
      printf '  - job: J%d\n    dependsOn: [%s]\n    steps:\n      - bash: ./tests/fixtures/runner-plan/scripts/ok.sh %d\n' "$i" "$( ((i > 1)) && printf 'J%d' $((i - 1)))" "$i"
    done
  } > "$f"
  start="$EPOCHREALTIME"
  rp pipeline --plan "$f"
  end="$EPOCHREALTIME"
  assert_success
  assert_equal "$(q 'len(d["stages"][0]["jobs"])')" "200"
  assert_equal "$(q 'd["stages"][0]["jobs"][199]["id"]')" "__default.J200"
  python3 -c 'import sys; e = float(sys.argv[2]) - float(sys.argv[1]); print(e); sys.exit(0 if e < 2 else 1)' "$start" "$end"
}

@test "S6: YAML anchors and aliases are resolved; tags that construct Python objects are refused" {
  rp pipeline --plan "$FX/s06-anchors.full.yml"
  assert_success
  assert_equal "$(q '[(j["id"], j["timeoutInMinutes"], j["steps"][0]["displayName"]) for j in d["stages"][0]["jobs"]]')" \
    '[["__default.First", 15, "Shared step"], ["__default.Second", 15, "Shared step"]]'
  rp pipeline --plan "$FX/s06-python-tag.full.yml"
  assert_failure 3
  assert_equal "$(codes)" '["yaml-error"]'
}

@test "S7: Unicode display names and stage names survive into the JSON unchanged" {
  rp pipeline --plan "$FX/s07-unicode.full.yml"
  assert_success
  assert_equal "$(q 'd["stages"][0]["id"]')" "Bühne"
  assert_equal "$(q 'd["stages"][0]["displayName"]')" "Étape 構築 🚀"
  assert_equal "$(q 'd["stages"][0]["jobs"][0]["id"]')" "Bühne.Compile"
  assert_equal "$(q 'd["stages"][0]["jobs"][0]["displayName"]')" "Compilación ✓"
  assert_equal "$(q 'd["stages"][0]["jobs"][0]["steps"][0]["displayName"]')" "Schritt «eins» — 一"
  assert_output --partial '"Étape 構築 🚀"'
}

@test "S8: a file with CRLF line endings plans the same as with LF" {
  local lf crlf="$BATS_TEST_TMPDIR/crlf.yml"
  python3 -c 'import sys; open(sys.argv[2], "wb").write(open(sys.argv[1], "rb").read().replace(b"\n", b"\r\n"))' "$FX/a16-matrix.full.yml" "$crlf"
  grep -q $'\r' "$crlf"
  rp pipeline --plan "$FX/a16-matrix.full.yml"
  assert_success
  lf="$(q '{k: v for k, v in d.items() if k != "source"}')"
  rp pipeline --plan "$crlf"
  assert_success
  assert_equal "$(q '{k: v for k, v in d.items() if k != "source"}')" "$lf"
}

@test "S9: duplicate keys in a mapping are an error, not a silent last-wins" {
  rp pipeline --plan "$FX/s09-duplicate-keys.full.yml"
  assert_failure 3
  assert_equal "$(codes)" '["yaml-error"]'
  assert_equal "$(q '"duplicate key" in d["errors"][0]["message"] and "bash" in d["errors"][0]["message"] and "line 6" in d["errors"][0]["message"]')" "true"
}

@test "S10: dependsOn: [] on a stage means no dependencies; omitted means the previous stage" {
  rp pipeline --plan "$FX/s10-depends-empty.full.yml"
  assert_success
  assert_equal "$(q '[(s["id"], s["dependsOn"]) for s in d["stages"]]')" '[["A", []], ["B", ["A"]], ["C", []]]'
}

@test "S11: a mapping file with CRLF, comments, blank lines and a connection name with spaces matches as with LF" {
  conn "my conn"
  rp pipeline --connections "$(mapping '# a comment\r\n\r\nBuild.Compile=my conn\r\n   \r\n')" --plan "$FX/connections.full.yml"
  assert_success
  assert_equal "$(q 'd["stages"][0]["jobs"][0]["connection"]')" "my conn"
}

@test "S12: a mapping file for a pipeline failing for another reason reports both errors together" {
  conn dev
  rp pipeline --connections "$(mapping 'Build.Compile=dev\nBuild.Nope=dev\n')" --plan "$FX/a05-task-steps.full.yml"
  assert_failure 3
  assert_equal "$(q 'sorted(set(e["code"] for e in d["errors"]))')" '["non-bash-step", "unknown-job"]'
}

@test "S13: a real-shaped pipeline with trigger, pr, pool and workspace plans valid with one warning each; misplaced, they are errors" {
  rp pipeline --plan "$FX/s13-real-shaped.full.yml"
  assert_success
  assert_equal "$(q '[w["path"] for w in d["warnings"]]')" \
    '["trigger", "pr", "pool", "stages[0].jobs[0].pool", "stages[0].jobs[0].workspace", "stages[0].jobs[1].pool"]'
  assert_equal "$(q 'd["errors"]')" "[]"
  rp pipeline --plan "$FX/s13-misplaced.full.yml"
  assert_failure 3
  assert_equal "$(q '[(e["code"], e["key"], e["path"]) for e in d["errors"]]')" \
    '[["unsupported-key", "trigger", "jobs[0].trigger"], ["non-bash-step", "pool", "jobs[0].steps[0]"]]'
}
