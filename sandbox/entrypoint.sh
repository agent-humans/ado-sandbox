#!/usr/bin/env bash
# Entry point of each job's sandbox container (interfaces §3, §13.4).
# Runs as root (PID 1), takes no arguments, then runs the job runner as vsts:
#   1. exits 2 when there is no job file, 4 when there is no job runner;
#   2. copies the read-only workspace /__w/_ci/source into /__w/1/s, owned by
#      vsts, unless the job's checkout is none (decision 0040);
#   3. sources ado-env.sh; with a service connection, sources
#      connections/env.sh and runs connections/login.sh as vsts (exit 4 on failure);
#   4. runs run-job.py as vsts, with the environment kept and no login shell
#      or profile, and exits with its exit code.
set -euo pipefail

CI_DIR=/opt/ci-sandbox
JOB_FILE=/__w/_ci/job/job.json
RESULT_FILE=/__w/_ci/job/result.json
SOURCE_DIR=/__w/_ci/source
SOURCES_DIR=/__w/1/s

# as_vsts <cmd...>: runs a command as vsts (UID and GID 1001), keeping the
# environment except for the user's own variables.
as_vsts() {
  setpriv --reuid=vsts --regid=vsts --init-groups \
    env HOME=/home/vsts USER=vsts LOGNAME=vsts "$@"
}

if [[ ! -f "$JOB_FILE" ]]; then
  echo "entrypoint: no job file at $JOB_FILE" >&2
  exit 2
fi
if [[ ! -f "$CI_DIR/run-job.py" ]]; then
  echo "entrypoint: job runner not installed" >&2
  exit 4
fi

# The job's mounted folders must be writable by vsts. On a Linux host they
# belong to the host user, so the folder itself (not its contents) is handed
# to vsts (decision 0060).
for dir in /__w/_ci/job /__w/1/a; do
  if [[ -d "$dir" ]] && ! as_vsts test -w "$dir"; then
    chown vsts:vsts "$dir"
  fi
done

checkout="$(python3 -c 'import json, sys
try:
    print(json.load(open(sys.argv[1], encoding="utf-8")).get("checkout") or "self")
except Exception:
    print("self")' "$JOB_FILE")"

if [[ "$checkout" != none && -d "$SOURCE_DIR" ]]; then
  # As root, so files only root can read are copied too. Anything that can't
  # be copied is reported and skipped rather than failing the job.
  if ! cp -a "$SOURCE_DIR/." "$SOURCES_DIR/"; then
    echo "entrypoint: warning: some workspace files could not be copied to $SOURCES_DIR" >&2
  fi
  chown -R -h vsts:vsts "$SOURCES_DIR"
fi

# shellcheck source=sandbox/ado-env.sh
source "$CI_DIR/ado-env.sh"

if [[ -n "${CI_SANDBOX_CONN_NAME:-}" ]]; then
  conn_name="$CI_SANDBOX_CONN_NAME"
  if [[ ! -f "$CI_DIR/connections/env.sh" || ! -f "$CI_DIR/connections/login.sh" ]]; then
    echo "entrypoint: service connection '$conn_name' is set, but the connection scripts aren't installed" >&2
    exit 4
  fi
  # shellcheck source=/dev/null
  if ! source "$CI_DIR/connections/env.sh"; then
    echo "entrypoint: setting up service connection '$conn_name' failed" >&2
    exit 4
  fi
  if ! (cd "$SOURCES_DIR" && as_vsts bash --noprofile --norc "$CI_DIR/connections/login.sh"); then
    echo "entrypoint: sign-in with service connection '$conn_name' failed" >&2
    exit 4
  fi
fi

cd "$SOURCES_DIR"
exec setpriv --reuid=vsts --regid=vsts --init-groups \
  env HOME=/home/vsts USER=vsts LOGNAME=vsts \
  python3 "$CI_DIR/run-job.py" "$JOB_FILE" "$RESULT_FILE"
