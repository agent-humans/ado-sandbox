#!/usr/bin/env bats
# Requirement: the conventions and hard requirements in AGENTS.md that a
# machine can check, moved out of prose into scripts/check-conventions.sh
# (decision 0031). Each test feeds the check one violating example.
# Covers: scripts/check-conventions.sh

setup() {
  load helpers/common
  T="$(make_repo scripts/check-conventions.sh)"
  git -C "$T" init -q
  printf '* text=auto eol=lf\n*.sh text eol=lf\n*.py text eol=lf\n*.conf text eol=lf\n*.txt text eol=lf\nDockerfile text eol=lf\nsandbox/* text eol=lf\n' > "$T/.gitattributes"
  printf '#!/usr/bin/env bash\nset -euo pipefail\necho ok\n' > "$T/scripts/good.sh"
  chmod +x "$T/scripts/good.sh" "$T/scripts/check-conventions.sh"
  printf '# CLAUDE.md\n\n<!-- Imports only. -->\n\n@AGENTS.md\n' > "$T/CLAUDE.md"
  # A stand-in shellcheck: reports a finding for any file containing BADLINT.
  mkdir -p "$BATS_TEST_TMPDIR/bin"
  printf '#!/usr/bin/env bash\nrc=0\nfor f in "$@"; do if grep -q BADLINT "$f"; then echo "$f: SC9999 bad"; rc=1; fi; done\nexit $rc\n' > "$BATS_TEST_TMPDIR/bin/fake-shellcheck"
  chmod +x "$BATS_TEST_TMPDIR/bin/fake-shellcheck"
  export SHELLCHECK="$BATS_TEST_TMPDIR/bin/fake-shellcheck"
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

@test "a shellcheck finding fails" {
  printf '#!/usr/bin/env bash\nset -euo pipefail\n# BADLINT\n' > "$T/scripts/lint.sh"
  check
  assert_failure
  assert_output --partial "SC9999"
}

@test "missing shellcheck fails, and the hook mode reports it as not verified without blocking" {
  export SHELLCHECK="$BATS_TEST_TMPDIR/bin/no-such-shellcheck"
  check
  assert_failure
  assert_output --partial "shellcheck is not installed"
  run bash "$T/scripts/check-conventions.sh" --hook stop <<< '{}'
  assert_success
  assert_output --partial "NOT VERIFIED"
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

@test "compose.yaml must be named ci-sandbox and mount the workspace at /__w/1/s" {
  printf 'name: ci-sandbox\nservices:\n  sandbox:\n    volumes:\n      - .:/__w/1/s\n' > "$T/compose.yaml"
  check
  assert_success
  printf 'name: other\nservices:\n  sandbox:\n    volumes:\n      - .:/__w/1/s\n' > "$T/compose.yaml"
  check
  assert_failure
  assert_output --partial "name: ci-sandbox"
  printf 'name: ci-sandbox\nservices:\n  sandbox:\n    volumes:\n      - .:/work\n' > "$T/compose.yaml"
  check
  assert_failure
  assert_output --partial "/__w/1/s"
}

@test "compose.yaml must not grant privilege, capabilities, host networking or the Docker socket" {
  local bad
  for bad in 'privileged: true' 'cap_add: [NET_ADMIN]' 'cap_add: [NET_RAW]' 'network_mode: host' '- /var/run/docker.sock:/var/run/docker.sock'; do
    printf 'name: ci-sandbox\nservices:\n  sandbox:\n    %s\n    volumes:\n      - .:/__w/1/s\n' "$bad" > "$T/compose.yaml"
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
  printf '#!/usr/bin/env bash\nset -euo pipefail\nexec run-pipeline.py "$@"\n' > "$T/sandbox/entrypoint.sh"
  printf 'import subprocess\nsubprocess.run(["pip", "install", "x"])\n' > "$T/sandbox/run-pipeline.py"
  check
  assert_failure
  assert_output --partial "sandbox/run-pipeline.py"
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
