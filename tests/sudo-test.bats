#!/usr/bin/env bats
# The step user and sudo in the ci-sandbox image (docs/specs/sandbox-image.md).
# Requirement: AGENTS.md hard requirement 7; decisions 0004 and 0060.
# Covers: Dockerfile sandbox/entrypoint.sh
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

@test "sandbox-image A4: the entry point runs the job runner as vsts, not root" {
  new_job "$(job_json 'echo "user=$(id -un) uid=$(id -u)"')"
  run run_job
  assert_success
  assert_output --partial "user=vsts uid=1001"
}

@test "sandbox-image A5: vsts can run sudo -n true" {
  run run_in_image 'id -un && sudo -n true && echo sudo-ok'
  assert_success
  assert_line --index 0 vsts
  assert_line sudo-ok
}

@test "sandbox-image A6: /etc/sudoers.d/vsts grants NOPASSWD: ALL and visudo -c passes" {
  run run_in_image 'sudo -n cat /etc/sudoers.d/vsts && sudo -n visudo -c'
  assert_success
  assert_output --regexp '(^|'$'\n'')vsts[[:space:]]+ALL=\(ALL(:ALL)?\)[[:space:]]+NOPASSWD:[[:space:]]*ALL'
}

@test "sandbox-image A7: vsts installs a small .deb built with dpkg-deb, with sudo dpkg -i" {
  run run_in_image 'set -e
    d="$(mktemp -d)"
    mkdir -p "$d/pkg/DEBIAN" "$d/pkg/usr/share/ci-sandbox-probe"
    printf "Package: ci-sandbox-probe\nVersion: 1.0\nArchitecture: all\nMaintainer: test <test@example.invalid>\nDescription: probe\n" > "$d/pkg/DEBIAN/control"
    echo probe > "$d/pkg/usr/share/ci-sandbox-probe/probe.txt"
    dpkg-deb --root-owner-group --build "$d/pkg" "$d/probe.deb" >/dev/null
    sudo -n dpkg -i "$d/probe.deb" >/dev/null
    dpkg-query -W -f="\${Status}\n" ci-sandbox-probe
    cat /usr/share/ci-sandbox-probe/probe.txt'
  assert_success
  assert_line "install ok installed"
  assert_line probe
}

@test "sandbox-image A24: vsts is UID 1001 and GID 1001 in group vsts" {
  run run_in_image 'id -u vsts; id -g vsts; id -gn vsts'
  assert_success
  assert_output $'1001\n1001\nvsts'
}

@test "sandbox-image A24: a workspace owned by another UID leaves vsts at 1001" {
  local vol="ci-sandbox-test-a24-$$"
  docker volume create "$vol" >/dev/null
  docker run --rm --network none -v "$vol:/w" --entrypoint bash "$SANDBOX_IMAGE" \
    -c 'echo hi > /w/file && chown -R 4242:4242 /w'
  new_job "$(job_json 'id -u; id -g; id -u vsts; id -g vsts; stat -c %u /__w/_ci/source/file')"
  run run_job -v "$vol:/__w/_ci/source:ro"
  docker volume rm "$vol" >/dev/null
  assert_success
  assert_output --partial $'1001\n1001\n1001\n1001\n4242'
}

@test "sandbox-image S4: sudo inside a step keeps PATH and the proxy variables" {
  # sudo's stderr is dropped: with --network none it warns that it can't
  # resolve the container's host name.
  new_job "$(job_json 'export PATH="/opt/s4-probe/bin:$PATH"; for v in PATH HTTP_PROXY HTTPS_PROXY NO_PROXY http_proxy https_proxy no_proxy; do echo "sudo $v=$(sudo -n printenv "$v" 2>/dev/null)"; done')"
  run run_job
  assert_success
  assert_line --regexp '^sudo PATH=/opt/s4-probe/bin:'
  local v
  for v in HTTP_PROXY HTTPS_PROXY http_proxy https_proxy; do assert_line "sudo $v=http://proxy:3128"; done
  for v in NO_PROXY no_proxy; do assert_line "sudo $v=localhost,127.0.0.1,::1"; done
}

@test "sandbox-image S9: a base image with a clashing UID and GID 1001 still gives vsts 1001:1001" {
  local base="ci-sandbox-test-s9-base-$$" tag="ci-sandbox-test-s9-$$" ctx
  ctx="$BATS_TEST_TMPDIR/s9"
  mkdir -p "$ctx"
  # User 1001 (in another group), and group 1001 as another user's primary group.
  printf '%s\n' 'FROM ubuntu:26.04' \
    'RUN groupadd -g 1001 g1001 && useradd -u 1001 -g 100 -m u1001 && useradd -u 2000 -g 1001 -m u2000' \
    | docker build -q -t "$base" - >/dev/null
  cp -r "$REPO_ROOT/sandbox" "$REPO_ROOT/.dockerignore" "$ctx/"
  sed "s#^FROM ubuntu:26.04#FROM $base#" "$REPO_ROOT/Dockerfile" > "$ctx/Dockerfile"
  grep -q "^FROM $base" "$ctx/Dockerfile"
  run build_image --tag "$tag" --context "$ctx"
  assert_success
  run docker run --rm --network none --entrypoint bash "$tag" -c 'id -u vsts; id -g vsts; id -gn vsts; getent passwd 1001 | cut -d: -f1; getent group 1001 | cut -d: -f1'
  docker rmi -f "$tag" "$base" >/dev/null
  assert_success
  assert_output $'1001\n1001\nvsts\nvsts\nvsts'
}
