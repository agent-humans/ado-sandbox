#!/usr/bin/env bash
# Runs as root inside a throwaway ubuntu:26.04 container started with
# --network none by tests/service-connections-test.bats. It reads a tar on
# stdin holding conn/ (a copy of sandbox/connections/) and fake-az, makes the
# vsts user (UID 1001), installs the fake az unless FAKE_AZ=missing, and then
# does what the entry point does for a mapped job (interfaces §13.4): sources
# env.sh and runs login.sh as vsts. It writes what it recorded as a tar on
# stdout. The hand-off variables come in through docker run -e NAME, never
# on a command line.
set -euo pipefail

mkdir -p /t
tar -x -f - -C /t

rec=/tmp/rec
mkdir -p "$rec"
chmod 0777 "$rec"
useradd -m -u 1001 -U -s /bin/bash vsts
mkdir -p /opt/ci-sandbox
cp -r /t/conn /opt/ci-sandbox/connections
chmod -R a+rX /opt/ci-sandbox
if [[ "${FAKE_AZ:-ok}" != "missing" ]]; then
  install -m 0755 /t/fake-az /usr/local/bin/az
fi

# shellcheck source=/dev/null
source /opt/ci-sandbox/connections/env.sh
env > "$rec/env-after-source"

rc=0
runuser -u vsts -- /opt/ci-sandbox/connections/login.sh > "$rec/out" 2>&1 || rc=$?
printf '%s\n' "$rc" > "$rec/rc"
find /dev/shm -type f > "$rec/shm-files"
printf '%s\n' "${servicePrincipalCertificatePath:-}" > "$rec/cert-var"

tar -C "$rec" -c -f - .
