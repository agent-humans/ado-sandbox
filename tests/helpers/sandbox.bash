# Helpers for tests of the ci-sandbox image (sandbox-image spec).
# Load after helpers/common: load helpers/common; load helpers/sandbox

# The image the tests build and run. CI_SANDBOX_TEST_IMAGE overrides the tag.
SANDBOX_IMAGE="${CI_SANDBOX_TEST_IMAGE:-ci-sandbox}"

# build_image [--tag <name>] [--context <dir>] [NAME=value...]: builds the
# image from the repository's Dockerfile (or <dir>), quietly, with each
# NAME=value as a --build-arg. Prints nothing on success.
build_image() {
  local tag="$SANDBOX_IMAGE" context="$REPO_ROOT" args=()
  while (($#)); do
    case "$1" in
      --tag) tag="$2"; shift 2 ;;
      --context) context="$2"; shift 2 ;;
      *) args+=(--build-arg "$1"); shift ;;
    esac
  done
  docker build -q -t "$tag" "${args[@]}" "$context" >/dev/null
}

# run_in_image <cmd...>: runs the command in the image as vsts, through a
# login shell, with no network and without the entry point.
run_in_image() {
  docker run --rm --network none --user vsts --entrypoint bash "$SANDBOX_IMAGE" -lc "$*"
}

# sandbox_tmpdir: prints a new empty folder that Docker can bind-mount.
# Docker Desktop and Colima share only $HOME on macOS, so there it is under
# ~/.cache; elsewhere under $BATS_TEST_TMPDIR. CI_SANDBOX_TEST_TMP overrides
# the base. sandbox_cleanup (in teardown) removes every folder made this way.
sandbox_tmpdir() {
  local base="${CI_SANDBOX_TEST_TMP:-}" dir
  if [[ -z "$base" ]]; then
    if [[ "$(uname -s)" == Darwin ]]; then base="$HOME/.cache/ci-sandbox-tests"; else base="$BATS_TEST_TMPDIR/mounts"; fi
  fi
  mkdir -p "$base"
  dir="$(mktemp -d "$base/t.XXXXXX")"
  chmod 0755 "$dir"
  printf '%s\n' "$dir" >> "$BATS_TEST_TMPDIR/.sandbox-dirs"
  printf '%s' "$dir"
}

# sandbox_cleanup: removes the folders sandbox_tmpdir made, including files
# vsts (UID 1001) wrote there, which the host user may not be able to delete.
sandbox_cleanup() {
  local list="$BATS_TEST_TMPDIR/.sandbox-dirs" dir
  [[ -f "$list" ]] || return 0
  while IFS= read -r dir; do
    [[ -d "$dir" ]] || continue
    chmod -R u+rwx "$dir" 2>/dev/null || true
    rm -rf "$dir" 2>/dev/null || docker run --rm --network none --user 0:0 -v "$dir:/target" \
      --entrypoint bash "$SANDBOX_IMAGE" -c 'rm -rf /target/* /target/.[!.]* /target/..?*' >/dev/null 2>&1 || true
    rm -rf "$dir" 2>/dev/null || true
  done < "$list"
  rm -f "$list"
}

# write_stub_runner <file>: writes a stand-in for /opt/ci-sandbox/run-job.py.
# It prints its arguments, then runs the job file's "stubScript" with
# bash --noprofile --norc and exits with that script's exit code.
write_stub_runner() {
  cat > "$1" <<'PY'
import json
import subprocess
import sys

print("stub-args=" + " ".join(sys.argv[1:]), flush=True)
with open(sys.argv[1], encoding="utf-8") as f:
    job = json.load(f)
code = subprocess.run(["bash", "--noprofile", "--norc", "-c", job.get("stubScript", "true")]).returncode
sys.exit(code)
PY
}

# new_job <job.json content>: makes a job folder holding job.json and a
# stub runner, and sets JOB_DIR and STUB. Run it with run_job.
new_job() {
  JOB_DIR="$(sandbox_tmpdir)"
  STUB="$(sandbox_tmpdir)/run-job.py"
  write_stub_runner "$STUB"
  printf '%s\n' "$1" > "$JOB_DIR/job.json"
}

# job_json <stubScript> [checkout]: prints a job file whose stub runs <stubScript>.
job_json() {
  python3 -c 'import json, sys; print(json.dumps({"job": {"id": "__default.Job"}, "checkout": sys.argv[2], "stubScript": sys.argv[1]}))' \
    "$1" "${2:-self}"
}

# run_job [docker run options...]: runs the image with its entry point, the
# job folder from new_job at /__w/_ci/job and the stub runner installed, no
# network. Extra options (mounts, -e) go before the image name.
run_job() {
  docker run --rm --network none \
    -v "$JOB_DIR:/__w/_ci/job" \
    -v "$STUB:/opt/ci-sandbox/run-job.py:ro" \
    "$@" "$SANDBOX_IMAGE"
}

# agent_arch: the AGENT_OSARCHITECTURE value expected for the Docker engine.
agent_arch() {
  case "$(docker version --format '{{.Server.Arch}}')" in
    amd64 | x86_64) echo X64 ;;
    arm64 | aarch64) echo ARM64 ;;
    *) echo unknown ;;
  esac
}
