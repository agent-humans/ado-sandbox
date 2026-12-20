#!/usr/bin/env bats
# Requirement: the conventions and hard requirements in AGENTS.md that a
# machine can check, moved out of prose into scripts/check-conventions.sh
# (decision 0036). Each test feeds the check one violating example.
# Covers: scripts/check-conventions.sh
# shellcheck disable=SC2119,SC2120 # check() passes optional arguments through
# shellcheck disable=SC2016 # step bodies are literal YAML text, never expanded here

setup() {
  load helpers/common
  T="$(make_repo scripts/check-conventions.sh)"
  git -C "$T" init -q
  printf '* text=auto eol=lf\n*.sh text eol=lf\n*.py text eol=lf\n*.conf text eol=lf\n*.txt text eol=lf\nDockerfile text eol=lf\nsandbox/* text eol=lf\n' > "$T/.gitattributes"
  printf '#!/usr/bin/env bash\nset -euo pipefail\necho ok\n' > "$T/scripts/good.sh"
  chmod +x "$T/scripts/good.sh" "$T/scripts/check-conventions.sh"
  printf '# CLAUDE.md\n\n<!-- Imports only. -->\n\n@AGENTS.md\n' > "$T/CLAUDE.md"
}

check() { run bash "$T/scripts/check-conventions.sh" "$@"; }

@test "a repository that follows the conventions passes" {
  check
  assert_success
  assert_output --partial "check-conventions: OK"
}

@test "a shell script without the env bash shebang fails" {
  printf '#!/bin/sh\nset -euo pipefail\n' > "$T/scripts/bad.sh"
  check
  assert_failure
  assert_output --partial "scripts/bad.sh"
  assert_output --partial "#!/usr/bin/env bash"
}

@test "a shell script without set -euo pipefail fails" {
  printf '#!/usr/bin/env bash\nset -u\n' > "$T/scripts/bad.sh"
  check
  assert_failure
  assert_output --partial "scripts/bad.sh"
  assert_output --partial "set -euo pipefail"
}

@test "a script may drop errexit only with a stated reason, and still needs set -u" {
  printf '#!/usr/bin/env bash\n# conventions: no-errexit (a hook must never crash)\nset -u\n' > "$T/scripts/hook.sh"
  chmod +x "$T/scripts/hook.sh"
  check
  assert_success
  printf '#!/usr/bin/env bash\n# conventions: no-errexit (a hook must never crash)\necho no set\n' > "$T/scripts/hook.sh"
  check
  assert_failure
  assert_output --partial "scripts/hook.sh"
}

@test "a shell script that isn't executable fails, in git's index too (seen in eval runs)" {
  printf '#!/usr/bin/env bash\nset -euo pipefail\n' > "$T/scripts/noexec.sh"
  check
  assert_failure
  assert_output --partial "scripts/noexec.sh"
  assert_output --partial "executable"
  chmod +x "$T/scripts/noexec.sh"
  check
  assert_success
  git -C "$T" add scripts/noexec.sh
  git -C "$T" update-index --chmod=-x scripts/noexec.sh
  check
  assert_failure
  assert_output --partial "scripts/noexec.sh"
}

@test "the hook mode blocks with exit 2 on a violation, but never twice in a row" {
  printf '#!/bin/sh\n' > "$T/scripts/bad.sh"
  run bash "$T/scripts/check-conventions.sh" --hook stop <<< '{}'
  assert_equal "$status" 2
  run bash "$T/scripts/check-conventions.sh" --hook stop <<< '{"stop_hook_active": true}'
  assert_success
}

@test "files that .gitattributes doesn't force to LF fail" {
  printf '* text=auto\n' > "$T/.gitattributes"
  check
  assert_failure
  assert_output --partial ".gitattributes"
  assert_output --partial "Dockerfile"
}

@test "CLAUDE.md with anything but imports, headings and comments fails" {
  printf '# CLAUDE.md\n\nAlways use tabs.\n\n@AGENTS.md\n' > "$T/CLAUDE.md"
  check
  assert_failure
  assert_output --partial "CLAUDE.md"
}

@test "Python that imports a third-party module other than yaml fails" {
  mkdir -p "$T/sandbox"
  printf 'import os\nimport yaml\nfrom collections import OrderedDict\n' > "$T/sandbox/ok.py"
  check
  assert_success
  printf 'import requests\n' > "$T/sandbox/bad.py"
  check
  assert_failure
  assert_output --partial "sandbox/bad.py"
  assert_output --partial "requests"
}

@test "Python test frameworks are refused: tests are bats only" {
  mkdir -p "$T/tests"
  printf 'def test_x():\n    pass\n' > "$T/tests/test_runner.py"
  check
  assert_failure
  assert_output --partial "tests/test_runner.py"
  rm "$T/tests/test_runner.py"
  mkdir -p "$T/sandbox"
  printf 'import unittest\n' > "$T/sandbox/x.py"
  check
  assert_failure
  assert_output --partial "unittest"
}

@test "a Dockerfile not based on a pinned ubuntu release fails" {
  printf 'FROM ubuntu:26.04\n' > "$T/Dockerfile"
  check
  assert_success
  printf 'FROM ubuntu:latest\n' > "$T/Dockerfile"
  check
  assert_failure
  assert_output --partial "Dockerfile"
  printf 'FROM debian:13\n' > "$T/Dockerfile"
  check
  assert_failure
}

@test "the sandbox and proxy images must use the same ubuntu tag" {
  printf 'FROM ubuntu:26.04\n' > "$T/Dockerfile"
  mkdir -p "$T/proxy"
  printf 'FROM ubuntu:24.04\n' > "$T/proxy/Dockerfile"
  check
  assert_failure
  assert_output --partial "proxy/Dockerfile"
}

@test "compose.yaml must be named ci-sandbox" {
  printf 'name: ci-sandbox\nservices:\n  sandbox:\n    volumes:\n      - .:/__w/_ci/source:ro\n' > "$T/compose.yaml"
  check
  assert_success
  printf 'name: other\nservices:\n  sandbox:\n    volumes:\n      - .:/__w/_ci/source:ro\n' > "$T/compose.yaml"
  check
  assert_failure
  assert_output --partial "name: ci-sandbox"
}

@test "compose.yaml never bind-mounts the host workspace writable (decision 0040)" {
  # /__w/1/s is a container-local copy; the workspace mounts read-only at /__w/_ci/source.
  printf 'name: ci-sandbox\nservices:\n  sandbox:\n    volumes:\n      - .:/__w/1/s\n' > "$T/compose.yaml"
  check
  assert_failure
  assert_output --partial "/__w/1/s"
  printf 'name: ci-sandbox\nservices:\n  sandbox:\n    volumes:\n      - .:/__w/_ci/source\n' > "$T/compose.yaml"
  check
  assert_failure
  assert_output --partial "/__w/_ci/source"
}

@test "compose.yaml must not grant privilege, capabilities, host networking or the Docker socket" {
  local bad
  for bad in 'privileged: true' 'cap_add: [NET_ADMIN]' 'cap_add: [NET_RAW]' 'network_mode: host' '- /var/run/docker.sock:/var/run/docker.sock'; do
    printf 'name: ci-sandbox\nservices:\n  sandbox:\n    %s\n    volumes:\n      - .:/__w/_ci/source:ro\n' "$bad" > "$T/compose.yaml"
    check
    assert_failure
    assert_output --partial "compose.yaml"
  done
}

@test "the sandbox's own code must not install or fetch anything" {
  mkdir -p "$T/sandbox"
  printf '#!/usr/bin/env bash\nset -euo pipefail\nsudo apt-get install -y jq\n' > "$T/sandbox/entrypoint.sh"
  check
  assert_failure
  assert_output --partial "sandbox/entrypoint.sh"
  printf '#!/usr/bin/env bash\nset -euo pipefail\nexec run-job.py "$@"\n' > "$T/sandbox/entrypoint.sh"
  printf 'import subprocess\nsubprocess.run(["pip", "install", "x"])\n' > "$T/sandbox/run-job.py"
  check
  assert_failure
  assert_output --partial "sandbox/run-job.py installs or fetches"
}

@test "the host-side runner must not install or fetch anything (decisions 0039, AGENTS.md)" {
  mkdir -p "$T/bin"
  printf 'import subprocess\nsubprocess.run(["curl ", "https://example.com"])\nsubprocess.run(["pip", "install", "x"])\n' > "$T/bin/run-pipeline.py"
  check
  assert_failure
  assert_output --partial "bin/run-pipeline.py installs or fetches"
}

@test "every file under sandbox/ is checked for installs, not only a fixed list" {
  mkdir -p "$T/sandbox/lib"
  printf '#!/usr/bin/env bash\nset -euo pipefail\nwget https://example.com/x\n' > "$T/sandbox/lib/setup-env.sh"
  check
  assert_failure
  assert_output --partial "sandbox/lib/setup-env.sh installs or fetches"
}

@test "a committed secret fails" {
  mkdir -p "$T/examples"
  printf 'token: %s%s\n' 'ghp_' 'abcdefghijklmnopqrstuvwxyz0123456789' > "$T/examples/steps.yml"
  check
  assert_failure
  assert_output --partial "examples/steps.yml"
  printf -- '-----BEGIN %s-----\n' 'RSA PRIVATE KEY' > "$T/examples/steps.yml"
  check
  assert_failure
}

@test "a skill without name and description frontmatter fails" {
  mkdir -p "$T/.claude/skills/demo"
  printf -- '---\nname: demo\ndescription: Use before demos.\n---\n\n# Demo\n' > "$T/.claude/skills/demo/SKILL.md"
  check
  assert_success
  printf -- '# Demo\n' > "$T/.claude/skills/demo/SKILL.md"
  check
  assert_failure
  assert_output --partial ".claude/skills/demo/SKILL.md"
}

# The no-inline-bash rule (docs/specs/fixtures.md acceptance 13-16, stress 6
# and 7; interfaces section 12; decision 0057). Test names start with the
# fixtures spec item they check.

# hello_script: the script the example steps call, in the throwaway repository.
hello_script() {
  mkdir -p "$T/examples"
  printf '#!/usr/bin/env bash\nset -euo pipefail\necho hello\n' > "$T/examples/hello.sh"
  chmod +x "$T/examples/hello.sh"
}

# steps_file <path> <yaml>: writes a step list into the throwaway repository.
steps_file() {
  mkdir -p "$(dirname "$T/$1")"
  printf '%s\n' "$2" > "$T/$1"
}

@test "fixtures acceptance 13: inline bodies fail, naming the file, the step and the reason" {
  hello_script
  local body
  steps_file examples/pipelines/multi.full.yml $'steps:\n- checkout: self\n- bash: |\n    ./examples/hello.sh\n    ./examples/hello.sh\n  displayName: Two calls'
  check
  assert_failure
  assert_output --partial "examples/pipelines/multi.full.yml"
  assert_output --partial "steps[1]"
  assert_output --partial "Two calls"
  assert_output --partial "more than one line"
  for body in './examples/hello.sh; true' './examples/hello.sh && true' './examples/hello.sh || true' \
    './examples/hello.sh | cat' './examples/hello.sh > out.txt' './examples/hello.sh `date`' './examples/hello.sh $(date)'; do
    steps_file examples/steps.yml "- script: '$body'"
    check
    assert_failure
    assert_output --partial "examples/steps.yml"
    assert_output --partial "steps[0]"
  done
  steps_file examples/steps.yml '- script: ./examples/hello.sh $(date)'
  check
  assert_output --partial '$('
  steps_file examples/steps.yml $'- bash: ./examples/missing.sh\n  displayName: Missing'
  check
  assert_failure
  assert_output --partial "Missing"
  assert_output --partial "doesn't exist"
  steps_file examples/steps.yml '- bash: echo hi'
  check
  assert_failure
  assert_output --partial "echo"
  assert_output --partial "not a script path"
}

@test "fixtures acceptance 13: one-line calls to a script file, with arguments and ADO macros, pass" {
  hello_script
  steps_file examples/steps.yml $'- bash: ./examples/hello.sh\n- bash: ./examples/hello.sh $(Configuration) --flag\n- script: $(Build.SourcesDirectory)/examples/hello.sh\n- script: $(System.DefaultWorkingDirectory)/examples/hello.sh "$(Build.BuildId)"'
  check
  assert_success
  steps_file examples/pipelines/ok.full.yml $'stages:\n- stage: A\n  jobs:\n  - job: B\n    steps:\n    - checkout: self\n    - bash: ./examples/hello.sh\n  - deployment: C\n    strategy:\n      runOnce:\n        deploy:\n          steps:\n          - script: ./examples/hello.sh'
  check
  assert_success
  steps_file examples/pipelines/ok.full.yml $'jobs:\n- deployment: C\n  strategy:\n    runOnce:\n      deploy:\n        steps:\n        - script: echo deep'
  check
  assert_failure
  assert_output --partial "examples/pipelines/ok.full.yml"
}

@test "fixtures acceptance 14: the rule covers tests/fixtures/, which the other rules skip" {
  hello_script
  mkdir -p "$T/tests/fixtures/runner-exec"
  printf '#!/bin/sh\n' > "$T/tests/fixtures/runner-exec/ignored.sh"
  check
  assert_success
  steps_file tests/fixtures/runner-exec/x.yml '- bash: echo inline'
  check
  assert_failure
  assert_output --partial "tests/fixtures/runner-exec/x.yml"
  refute_output --partial "ignored.sh"
}

@test "fixtures acceptance 15: an inline-bash line with a reason exempts a file; with an empty reason it fails" {
  hello_script
  steps_file examples/pipelines/synthetic-task.full.yml $'# conventions: inline-bash (tests that a task step is rejected)\nsteps:\n- bash: echo never runs\n- task: Bash@3'
  check
  assert_success
  steps_file examples/pipelines/synthetic-task.full.yml $'# conventions: inline-bash ()\nsteps:\n- bash: echo never runs'
  check
  assert_failure
  assert_output --partial "examples/pipelines/synthetic-task.full.yml"
  assert_output --partial "reason"
}

@test "fixtures acceptance 15: within examples/pipelines/ only synthetic-task and synthetic-unexpanded carry the exemption" {
  run grep -rlE '^[[:space:]]*#[[:space:]]*conventions:[[:space:]]*inline-bash' "$REPO_ROOT/examples"
  assert_success
  assert_equal "$(printf '%s\n' "${lines[@]#"$REPO_ROOT"/}" | sort | tr '\n' ' ')" \
    "examples/pipelines/synthetic-task.full.yml examples/pipelines/synthetic-unexpanded.full.yml "
}

@test "fixtures acceptance 16: every pipeline and step list in the repository passes the rule" {
  run bash "$REPO_ROOT/scripts/check-conventions.sh"
  assert_success
  run find "$REPO_ROOT/examples" -name '*.yml'
  assert_output --partial "examples/steps.yml"
}

@test "fixtures stress 6: the rule judges the body YAML produces, not the source line" {
  hello_script
  steps_file examples/steps.yml $'- bash: |\n    ./examples/hello.sh\n'
  check
  assert_success
  steps_file examples/steps.yml $'- bash: |\n    ./examples/hello.sh\n    ./examples/hello.sh\n'
  check
  assert_failure
  assert_output --partial "more than one line"
  steps_file examples/steps.yml '- bash: ./examples/../../outside.sh'
  touch "$BATS_TEST_TMPDIR/outside.sh"
  check
  assert_failure
  assert_output --partial "leaves the repository"
  steps_file examples/steps.yml '- bash: ./examples'
  check
  assert_failure
  assert_output --partial "folder"
}

@test "fixtures stress 7: a fixture that is invalid YAML on purpose doesn't crash the check, and the other rules still run" {
  hello_script
  steps_file tests/fixtures/runner-plan/yaml-error.yml $'steps:\n- bash: [unclosed\n  : :'
  check
  assert_success
  refute_output --partial "Traceback"
  printf '#!/bin/sh\n' > "$T/scripts/bad.sh"
  check
  assert_failure
  assert_output --partial "scripts/bad.sh"
  refute_output --partial "Traceback"
}

@test "a bats test without a Requirement or Covers line fails" {
  mkdir -p "$T/tests/fixtures"
  printf '#!/usr/bin/env bats\n# Requirement: x\n# Covers: Dockerfile\n' > "$T/tests/ok-test.bats"
  printf 'not a test\n' > "$T/tests/fixtures/ignored-test.bats"
  check
  assert_success
  printf '#!/usr/bin/env bats\n# Covers: Dockerfile\n' > "$T/tests/bad-test.bats"
  check
  assert_failure
  assert_output --partial "tests/bad-test.bats"
  assert_output --partial "# Requirement:"
}
