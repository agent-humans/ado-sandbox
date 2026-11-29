# Shared setup for ci-sandbox bats tests (decision 0019).
# Load it from a test's setup(): load helpers/common

# The repository root: the nearest folder above the test that holds AGENTS.md.
REPO_ROOT="$(cd "$BATS_TEST_DIRNAME" && while [[ ! -f AGENTS.md && "$PWD" != "/" ]]; do cd ..; done && pwd)"

# The assertion libraries come from node_modules (decision 0034).
BATS_LIBS="$REPO_ROOT/node_modules"
if [[ ! -f "$BATS_LIBS/bats-support/load.bash" ]]; then
  echo "The bats libraries aren't installed in $BATS_LIBS. Run: pnpm install --frozen-lockfile (decision 0034)" >&2
  return 1
fi

load "$BATS_LIBS/bats-support/load"
load "$BATS_LIBS/bats-assert/load"
load "$BATS_LIBS/bats-file/load"

# Skips the test when Docker isn't usable. A skipped test is UNVERIFIED.
require_docker() {
  if ! command -v docker >/dev/null 2>&1 || ! docker info >/dev/null 2>&1; then
    skip "Docker is not available, so this test is UNVERIFIED"
  fi
}

# Skips the test when not on Windows (Git Bash with cygpath). For checks of
# Windows path handling only.
require_windows() {
  command -v cygpath >/dev/null 2>&1 || skip "Windows-only check (needs cygpath)"
}

# make_repo <path>...: copies the given repository paths into a throwaway
# repository under $BATS_TEST_TMPDIR and prints its root. Scripts that locate
# the repository relative to themselves then work on the copy.
make_repo() {
  local dest="$BATS_TEST_TMPDIR/repo" p
  mkdir -p "$dest"
  for p in "$@"; do
    mkdir -p "$dest/$(dirname "$p")"
    cp -r "$REPO_ROOT/$p" "$dest/$p"
  done
  printf '%s' "$dest"
}

# sed_inplace <sed script> <file>: edits a file in place. Portable across GNU
# sed (Linux, Git Bash) and BSD sed (macOS), which spell -i differently.
sed_inplace() { sed "$1" "$2" > "$2.sed-tmp" && mv "$2.sed-tmp" "$2"; }

# Set file times with touch -t CCYYMMDDhhmm, which GNU and BSD touch both
# accept; touch -d is GNU only.

# win_path <path>: the Windows spelling of a path (needs require_windows).
win_path() { cygpath -w "$1"; }

# fixture <name>: the path of a file in tests/fixtures/.
fixture() { printf '%s' "$REPO_ROOT/tests/fixtures/$1"; }
