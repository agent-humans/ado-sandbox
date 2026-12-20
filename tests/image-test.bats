#!/usr/bin/env bats
# The ci-sandbox image: base, toolchain, proxy settings, entry point and the
# workspace copy (docs/specs/sandbox-image.md; architecture §4.1, interfaces
# §1, §3, §4, §11, §13.4).
# Requirement: AGENTS.md hard requirements 4, 7 and 8; decisions 0003, 0038, 0040, 0046, 0060.
# Covers: Dockerfile sandbox/entrypoint.sh sandbox/ado-env.sh sandbox/toolchain/* .dockerignore .gitattributes
# bats file_tags=docker

setup_file() {
  load helpers/common
  load helpers/sandbox
  require_docker
  build_image
}

setup() {
  load helpers/common
  load helpers/sandbox
  require_docker
}

teardown() {
  sandbox_cleanup
}

# --- Base image and toolchain ---

@test "sandbox-image A1: the Dockerfile's FROM is ubuntu:26.04 and the image is Ubuntu 26.04 (HR4)" {
  run grep -m1 -E '^FROM[[:space:]]' "$REPO_ROOT/Dockerfile"
  assert_output "FROM ubuntu:26.04"
  run run_in_image 'grep "^VERSION_ID=" /etc/os-release'
  assert_success
  assert_output 'VERSION_ID="26.04"'
}

@test "sandbox-image A2: docker build succeeds with no build args" {
  run docker build -q -t "$SANDBOX_IMAGE" "$REPO_ROOT"
  assert_success
}

@test "sandbox-image A3: the base packages are on PATH and python3 imports yaml" {
  run run_in_image 'for c in bash sudo git jq curl wget zip unzip python3; do command -v "$c" >/dev/null || echo "missing $c"; done; python3 -c "import yaml; print(\"yaml-ok\")"'
  assert_success
  assert_output yaml-ok
}

@test "sandbox-image A22: the image is built for the engine's native architecture and AGENT_OSARCHITECTURE matches (decision 0046)" {
  local arch
  arch="$(docker version --format '{{.Server.Arch}}')"
  run docker image inspect --format '{{.Architecture}}' "$SANDBOX_IMAGE"
  assert_output "$arch"
  new_job "$(job_json 'echo "arch=$AGENT_OSARCHITECTURE"')"
  run run_job
  assert_success
  assert_line "arch=$(agent_arch)"
  refute_line "arch=unknown"
}

# --- Proxy settings ---

@test "sandbox-image A8: the proxy variables are set for vsts, in both cases" {
  run run_in_image 'printenv HTTP_PROXY HTTPS_PROXY NO_PROXY http_proxy https_proxy no_proxy'
  assert_success
  assert_output $'http://proxy:3128\nhttp://proxy:3128\nlocalhost,127.0.0.1,::1\nhttp://proxy:3128\nhttp://proxy:3128\nlocalhost,127.0.0.1,::1'
}

@test "sandbox-image A9: sudo env still shows the proxy variables" {
  run run_in_image 'sudo -n env'
  assert_success
  local v
  for v in HTTP_PROXY HTTPS_PROXY http_proxy https_proxy; do assert_line "$v=http://proxy:3128"; done
  for v in NO_PROXY no_proxy; do assert_line "$v=localhost,127.0.0.1,::1"; done
}

@test "sandbox-image A10: apt and the system gitconfig use http://proxy:3128" {
  run run_in_image 'apt-config dump; echo "git=$(git config --system http.proxy)"'
  assert_success
  assert_line 'Acquire::http::Proxy "http://proxy:3128";'
  assert_line 'git=http://proxy:3128'
}

@test "sandbox-image A10a: RUN lines in the custom section build without the run-time proxy (architecture §4.1: the build has normal network access)" {
  local ctx="$BATS_TEST_TMPDIR/a10a" tag="ci-sandbox-test-a10a-$$"
  mkdir -p "$ctx"
  # The RUN line fails the build if it sees the run-time proxy anywhere.
  printf '%s\n' "FROM $SANDBOX_IMAGE" \
    'RUN if env | grep -i "_proxy="; then exit 11; fi; if apt-config dump | grep "proxy:3128"; then exit 12; fi; if git config http.proxy; then exit 13; fi; echo direct-ok' \
    > "$ctx/Dockerfile"
  run docker build --no-cache -t "$tag" "$ctx"
  docker rmi -f "$tag" >/dev/null 2>&1 || true
  assert_success
  assert_output --partial direct-ok
}

# --- Entry point ---

@test "sandbox-image A11: the entry point runs run-job.py with the job and result files as vsts and exits with its code" {
  local code
  for code in 0 1 2; do
    new_job "$(job_json "id -un; exit $code")"
    run run_job
    assert_equal "$status" "$code"
    assert_line "stub-args=/__w/_ci/job/job.json /__w/_ci/job/result.json"
    assert_line vsts
  done
}

@test "sandbox-image A12: a missing job file exits 2 with the interfaces §3 message, without running the job runner" {
  new_job "$(job_json 'touch /__w/_ci/job/ran')"
  rm "$JOB_DIR/job.json"
  run run_job
  assert_equal "$status" 2
  assert_output --partial "entrypoint: no job file at /__w/_ci/job/job.json"
  assert_file_not_exists "$JOB_DIR/ran"
}

@test "sandbox-image A13: a missing job runner exits 4 with 'entrypoint: job runner not installed'" {
  local ctx="$BATS_TEST_TMPDIR/a13" tag="ci-sandbox-test-a13-$$"
  mkdir -p "$ctx"
  printf '%s\n' "FROM $SANDBOX_IMAGE" 'RUN rm -f /opt/ci-sandbox/run-job.py' > "$ctx/Dockerfile"
  docker build -q -t "$tag" "$ctx" >/dev/null
  new_job "$(job_json true)"
  run docker run --rm --network none -v "$JOB_DIR:/__w/_ci/job" "$tag"
  docker rmi -f "$tag" >/dev/null 2>&1 || true
  assert_equal "$status" 4
  assert_output --partial "entrypoint: job runner not installed"
}

@test "sandbox-image A14: the job runner sees every predefined variable of interfaces §3" {
  new_job "$(job_json 'for v in TF_BUILD AGENT_OS AGENT_OSARCHITECTURE AGENT_NAME AGENT_TEMPDIRECTORY AGENT_TOOLSDIRECTORY AGENT_WORKFOLDER BUILD_SOURCESDIRECTORY BUILD_REPOSITORY_LOCALPATH BUILD_ARTIFACTSTAGINGDIRECTORY BUILD_STAGINGDIRECTORY BUILD_BINARIESDIRECTORY BUILD_BUILDID BUILD_REASON SYSTEM_DEFAULTWORKINGDIRECTORY SYSTEM_TEAMPROJECT SYSTEM_COLLECTIONURI; do echo "$v=${!v-<unset>}"; done')"
  run run_job
  assert_success
  assert_line "TF_BUILD=True"
  assert_line "AGENT_OS=Linux"
  assert_line "AGENT_OSARCHITECTURE=$(agent_arch)"
  assert_line "AGENT_NAME=ci-sandbox"
  assert_line "AGENT_TEMPDIRECTORY=/__w/_temp"
  assert_line "AGENT_TOOLSDIRECTORY=/opt/hostedtoolcache"
  assert_line "AGENT_WORKFOLDER=/__w"
  assert_line "BUILD_SOURCESDIRECTORY=/__w/1/s"
  assert_line "BUILD_REPOSITORY_LOCALPATH=/__w/1/s"
  assert_line "BUILD_ARTIFACTSTAGINGDIRECTORY=/__w/1/a"
  assert_line "BUILD_STAGINGDIRECTORY=/__w/1/a"
  assert_line "BUILD_BINARIESDIRECTORY=/__w/1/b"
  assert_line "BUILD_BUILDID=1"
  assert_line "BUILD_REASON=Manual"
  assert_line "SYSTEM_DEFAULTWORKINGDIRECTORY=/__w/1/s"
  assert_line "SYSTEM_TEAMPROJECT=ci-sandbox"
  assert_line "SYSTEM_COLLECTIONURI=https://dev.azure.invalid/"
}

@test "sandbox-image A15: /__w/1/s, /__w/1/a, /__w/1/b and /__w/_temp exist and vsts can write to them" {
  run run_in_image 'for d in /__w/1/s /__w/1/a /__w/1/b /__w/_temp; do touch "$d/probe" && echo "ok $d"; done'
  assert_success
  assert_output $'ok /__w/1/s\nok /__w/1/a\nok /__w/1/b\nok /__w/_temp'
}

@test "sandbox-image A20: the read-only workspace is copied into /__w/1/s, owned by vsts, and a step's change leaves it unchanged (decision 0040)" {
  local ws
  ws="$(sandbox_tmpdir)"
  echo original > "$ws/file.txt"
  mkdir -p "$ws/sub"
  echo nested > "$ws/sub/n.txt"
  new_job "$(job_json 'stat -c "%U %n" /__w/1/s/file.txt /__w/1/s/sub/n.txt; echo changed > /__w/1/s/file.txt; rm /__w/1/s/sub/n.txt; cat /__w/1/s/file.txt')"
  run run_job -v "$ws:/__w/_ci/source:ro"
  assert_success
  assert_line "vsts /__w/1/s/file.txt"
  assert_line "vsts /__w/1/s/sub/n.txt"
  assert_line changed
  run cat "$ws/file.txt" "$ws/sub/n.txt"
  assert_output $'original\nnested'
}

@test "sandbox-image A21: with checkout none, /__w/1/s exists and is empty" {
  local ws
  ws="$(sandbox_tmpdir)"
  echo original > "$ws/file.txt"
  new_job "$(job_json 'test -d /__w/1/s && echo "entries=$(ls -A /__w/1/s | wc -l)"' none)"
  run run_job -v "$ws:/__w/_ci/source:ro"
  assert_success
  assert_line "entries=0"
}

@test "sandbox-image A23: with a connection, env.sh and login.sh run after the copy and before the job runner; a failed login exits 4 (interfaces §13.4)" {
  local ws hooks
  ws="$(sandbox_tmpdir)"
  hooks="$(sandbox_tmpdir)"
  echo original > "$ws/file.txt"
  printf '%s\n' 'export servicePrincipalId="from-env-sh"' 'echo "env-sh ran as $(id -un)"' > "$hooks/env.sh"
  printf '%s\n' '#!/usr/bin/env bash' 'echo "login ran as $(id -un), copy=$(cat /__w/1/s/file.txt), spn=$servicePrincipalId"' \
    'exit "${CI_SANDBOX_TEST_LOGIN_EXIT:-0}"' > "$hooks/login.sh"
  chmod 0755 "$hooks/login.sh"
  new_job "$(job_json 'echo "runner sees spn=${servicePrincipalId-<unset>}"')"

  run run_job -v "$ws:/__w/_ci/source:ro" -v "$hooks:/opt/ci-sandbox/connections:ro" -e CI_SANDBOX_CONN_NAME=dev
  assert_success
  assert_line "env-sh ran as root"
  assert_line "login ran as vsts, copy=original, spn=from-env-sh"
  assert_line "runner sees spn=from-env-sh"
  # The order: env.sh, then login.sh, then the job runner.
  assert_line --index 0 "env-sh ran as root"
  assert_line --index 1 --partial "login ran as vsts"

  run run_job -v "$ws:/__w/_ci/source:ro" -v "$hooks:/opt/ci-sandbox/connections:ro" -e CI_SANDBOX_CONN_NAME=dev -e CI_SANDBOX_TEST_LOGIN_EXIT=1
  assert_equal "$status" 4
  refute_line --partial "stub-args="

  run run_job -v "$ws:/__w/_ci/source:ro" -v "$hooks:/opt/ci-sandbox/connections:ro"
  assert_success
  refute_line --partial "env-sh ran"
  refute_line --partial "login ran"
  assert_line "runner sees spn=<unset>"
}

@test "sandbox-image A25: a file a step writes to /__w/1/a is owned by 1001:1001 on the host folder (on a Linux engine)" {
  local art
  art="$(sandbox_tmpdir)"
  new_job "$(job_json 'echo out > /__w/1/a/out.txt')"
  run run_job -v "$art:/__w/1/a"
  assert_success
  assert_file_exists "$art/out.txt"
  if [[ "$(uname -s)" == Linux ]]; then
    run stat -c '%u:%g' "$art/out.txt"
    assert_output "1001:1001"
  fi
}

# --- Dockerfile structure, build args and the build context ---

@test "sandbox-image A16: the Dockerfile ends with the marked custom toolchain section" {
  local marker='# ---- Custom toolchain: add your own tools below this line ----'
  run grep -cxF "$marker" "$REPO_ROOT/Dockerfile"
  assert_output 1
  # Only comments and blank lines follow the marker.
  run bash -c "sed -n '/^# ---- Custom toolchain: add your own tools below this line ----\$/,\$p' '$REPO_ROOT/Dockerfile' | tail -n +2 | grep -vE '^[[:space:]]*(#|\$)'"
  assert_failure
  assert_output ""
}

@test "sandbox-image A17: INSTALL_PWSH=true without sandbox/toolchain/install-optional.sh still builds (the hook is skipped)" {
  local ctx="$BATS_TEST_TMPDIR/a17" tag="ci-sandbox-test-a17-$$"
  mkdir -p "$ctx"
  cp -r "$REPO_ROOT/Dockerfile" "$REPO_ROOT/.dockerignore" "$REPO_ROOT/sandbox" "$ctx/"
  rm -f "$ctx/sandbox/toolchain/install-optional.sh"
  run build_image --tag "$tag" --context "$ctx" INSTALL_PWSH=true
  docker rmi -f "$tag" >/dev/null 2>&1 || true
  assert_success
}

@test "sandbox-image A18: .gitattributes forces eol=lf for *.sh, *.py, *.conf, *.txt, Dockerfile and sandbox/*" {
  cd "$REPO_ROOT"
  local p
  for p in x.sh x.py x.conf x.txt Dockerfile sandbox/x sandbox/entrypoint.sh; do
    run git check-attr eol -- "$p"
    assert_output "$p: eol: lf"
  done
}

@test "sandbox-image A19: the build context excludes node_modules/, .git/ and runs/" {
  local ctx="$BATS_TEST_TMPDIR/a19" id
  mkdir -p "$ctx/node_modules/x" "$ctx/.git/x" "$ctx/runs/repo/1" "$ctx/sandbox"
  touch "$ctx/node_modules/x/f" "$ctx/.git/x/f" "$ctx/runs/repo/1/f" "$ctx/sandbox/kept"
  cp "$REPO_ROOT/.dockerignore" "$ctx/"
  printf '%s\n' 'FROM ubuntu:26.04' 'COPY . /ctx' \
    'RUN test ! -e /ctx/node_modules && test ! -e /ctx/.git && test ! -e /ctx/runs && test -f /ctx/sandbox/kept' \
    > "$ctx/probe.Dockerfile"
  run docker build -q --network none -f "$ctx/probe.Dockerfile" "$ctx"
  assert_success
  docker rmi -f "${output##*$'\n'}" >/dev/null 2>&1 || true
}

# --- Stress cases ---

@test "sandbox-image S1: a CRLF script in sandbox/ is checked out with LF, and the entry point still runs" {
  local repo="$BATS_TEST_TMPDIR/s1"
  mkdir -p "$repo/sandbox"
  cp "$REPO_ROOT/.gitattributes" "$repo/"
  printf '#!/usr/bin/env bash\r\necho crlf\r\n' > "$repo/sandbox/crlf.sh"
  cd "$repo"
  git init -q . && git add -A && git -c user.name=t -c user.email=t@example.invalid commit -qm crlf
  rm sandbox/crlf.sh && git checkout -- sandbox/crlf.sh
  run git check-attr eol -- sandbox/crlf.sh
  assert_output "sandbox/crlf.sh: eol: lf"
  run grep -c $'\r' sandbox/crlf.sh
  assert_output 0
  run bash sandbox/crlf.sh
  assert_output crlf
  # The entry point in the image has no CR either, and runs.
  run run_in_image 'grep -c $'"'"'\r'"'"' /opt/ci-sandbox/entrypoint.sh /opt/ci-sandbox/ado-env.sh'
  assert_output $'/opt/ci-sandbox/entrypoint.sh:0\n/opt/ci-sandbox/ado-env.sh:0'
  new_job "$(job_json 'echo ran')"
  run run_job
  assert_success
  assert_line ran
}

@test "sandbox-image S2: a workspace path and file names with spaces, quotes and \$ are copied unchanged" {
  local ws
  ws="$(sandbox_tmpdir)/my ws 'q' \"d\" \$HOME"
  mkdir -p "$ws/dir with space/\$(x)"
  echo one > "$ws/a b.txt"
  echo two > "$ws/it's \"q\".txt"
  echo three > "$ws/\$PATH \$(id).txt"
  echo four > "$ws/dir with space/\$(x)/\`b\`.txt"
  local expected
  expected="$(cd "$ws" && find . -type f -print0 | sort -z | xargs -0 sha256sum)"
  new_job "$(job_json 'cd /__w/1/s && find . -type f -print0 | sort -z | xargs -0 sha256sum')"
  run run_job -v "$ws:/__w/_ci/source:ro"
  assert_success
  assert_output --partial "$expected"
}

@test "sandbox-image S3: the job runner's exit codes 1, 2, 4 and 130 pass through unchanged" {
  local code
  for code in 1 2 4 130; do
    new_job "$(job_json "exit $code")"
    run run_job
    assert_equal "$status" "$code"
  done
}

@test "sandbox-image S5: the job runner does not inherit anything from login or user profiles" {
  local prof
  prof="$(sandbox_tmpdir)"
  echo 'export S5_MARKER=profile' > "$prof/profile"
  new_job "$(job_json 'echo "marker=${S5_MARKER-unset}"; shopt -q login_shell && echo login || echo not-login')"
  run run_job \
    -v "$prof/profile:/home/vsts/.bashrc:ro" -v "$prof/profile:/home/vsts/.profile:ro" \
    -v "$prof/profile:/home/vsts/.bash_profile:ro" -v "$prof/profile:/etc/profile.d/zz-s5.sh:ro" \
    -v "$prof/profile:/root/.bashrc:ro" -v "$prof/profile:/root/.profile:ro"
  assert_success
  assert_line "marker=unset"
}

@test "sandbox-image S6: building twice with no change uses the cache for every layer, with no network" {
  local first second
  first="$(docker build -q "$REPO_ROOT")"
  run docker build -q --network none "$REPO_ROOT"
  assert_success
  second="${output##*$'\n'}"
  assert_equal "$second" "$first"
}

@test "sandbox-image S7: a workspace owned by another host UID is copied, and the copy is owned by vsts" {
  local vol="ci-sandbox-test-s7-$$"
  docker volume create "$vol" >/dev/null
  docker run --rm --network none -v "$vol:/w" --entrypoint bash "$SANDBOX_IMAGE" \
    -c 'mkdir -p /w/d && echo hi > /w/d/f && echo top > /w/t && chown -R 4242:4242 /w && chmod -R go-rwx /w'
  new_job "$(job_json 'cat /__w/1/s/d/f /__w/1/s/t; echo "not-vsts=$(find /__w/1/s ! -user vsts | wc -l)"')"
  run run_job -v "$vol:/__w/_ci/source:ro"
  docker volume rm "$vol" >/dev/null
  assert_success
  assert_line hi
  assert_line top
  assert_line "not-vsts=0"
}

@test "sandbox-image S8: symlinks, empty folders and root-only files in the workspace don't fail the job" {
  local ws
  ws="$(sandbox_tmpdir)"
  echo target > "$ws/target.txt"
  ln -s target.txt "$ws/link.txt"
  ln -s does-not-exist "$ws/dangling"
  mkdir -p "$ws/empty/inner-empty"
  echo secret > "$ws/root-only.txt"
  chmod 000 "$ws/root-only.txt"
  new_job "$(job_json 'cd /__w/1/s; readlink link.txt; readlink dangling; test -d empty/inner-empty && echo empty-ok; echo ran')"
  run run_job -v "$ws:/__w/_ci/source:ro"
  chmod 600 "$ws/root-only.txt"
  assert_success
  assert_line target.txt
  assert_line does-not-exist
  assert_line empty-ok
  assert_line ran
}
