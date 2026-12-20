#!/usr/bin/env bash
# Checks the conventions and hard requirements from AGENTS.md that a machine
# can check, so they don't have to live in prose (decision 0036). Rules that
# apply to files not written yet (Dockerfile, compose.yaml, sandbox/) start
# working as soon as those files exist.
#
# Usage:
#   scripts/check-conventions.sh               report; exit 0 (OK) or 1
#   scripts/check-conventions.sh --hook stop   Stop hook: exit 2 on problems,
#                                              never twice in a row; it reports,
#                                              but doesn't block on, a missing python3
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

hook=0
input=""
if [[ "${1:-}" == "--hook" ]]; then
  hook=1
  input="$(cat)"
fi

problems=()
notes=()
fail() { problems+=("$*"); }

# Every file in the repository that git tracks or would track. Without git,
# every file. Fixtures, installed packages and recorded eval runs are skipped.
list_files() {
  if git rev-parse --git-dir >/dev/null 2>&1; then
    { git ls-files -z; git ls-files --others --exclude-standard -z; } | tr '\0' '\n'
  else
    find . -type f -not -path './.git/*' | sed 's#^\./##'
  fi | sort -u | grep -vE '^(node_modules/|tests/fixtures/|eval/agent-text/(runs|results)/)' || true
}
files=()
while IFS= read -r f; do [[ -f "$f" ]] && files+=("$f"); done < <(list_files)

shell_files=()
python_files=()
for f in "${files[@]}"; do
  case "$f" in
    *.sh) shell_files+=("$f") ;;
    *.py) python_files+=("$f") ;;
    bin/*) head -n1 "$f" | grep -q bash && shell_files+=("$f") ;;
  esac
done

# 1. Shell scripts: env bash shebang, and set -euo pipefail. A script that
#    must not stop on errors (a hook that has to report, not crash) says so
#    with "# conventions: no-errexit (<reason>)" and still needs set -u.
for f in "${shell_files[@]}"; do
  [[ "$(head -n1 "$f")" == "#!/usr/bin/env bash" ]] || fail "$f: the first line must be #!/usr/bin/env bash."
  if grep -qE '^# conventions: no-errexit \(.+\)' "$f"; then
    grep -qE '^set -[a-z]*u' "$f" || fail "$f: no-errexit scripts still need set -u."
  else
    grep -qxE 'set -euo pipefail' "$f" || fail "$f: needs set -euo pipefail (or a '# conventions: no-errexit (<reason>)' line and set -u)."
  fi
  # Executable, in the working tree and in git's index, so the documented
  # commands run as written (every eval run hit "Permission denied").
  mode="$(git ls-files -s -- "$f" 2>/dev/null | awk '{print $1}')"
  if [[ ! -x "$f" || ( -n "$mode" && "$mode" != "100755" ) ]]; then
    fail "$f must be executable (chmod +x, and git update-index --chmod=+x)."
  fi
done

# 2. ShellCheck is scripts/check-shell.sh (decision 0035), not repeated here.

# 3. .gitattributes forces LF for scripts, configs and the sandbox.
if git rev-parse --git-dir >/dev/null 2>&1; then
  for p in x.sh x.py x.conf x.txt Dockerfile sandbox/x; do
    [[ "$(git check-attr eol -- "$p" | sed 's/.*: eol: //')" == "lf" ]] || fail ".gitattributes must force eol=lf for $p."
  done
fi

# 4. CLAUDE.md holds only imports, headings, comments and blank lines.
if [[ -f CLAUDE.md ]]; then
  if grep -vqE '^(@[^[:space:]]+|#.*|<!--.*-->|[[:space:]]*)$' CLAUDE.md; then
    fail "CLAUDE.md may only import other files (@path); put rules in AGENTS.md."
  fi
fi

# 5 and 6. Python: standard library and yaml only; no Python test frameworks.
for f in "${files[@]}"; do
  case "$(basename "$f")" in
    test_*.py|*_test.py|conftest.py|pytest.ini|tox.ini) fail "$f: tests are bats only, no Python test frameworks." ;;
  esac
done
if (( ${#python_files[@]} > 0 )); then
  py="$(command -v python3 || true)"
  if [[ -z "$py" ]]; then
    notes+=("python3 is not installed, so Python imports are NOT VERIFIED")
  else
    while IFS= read -r line; do
      [[ -n "$line" ]] && fail "$line"
    done < <("$py" -I - "${python_files[@]}" <<'PY'
import ast, sys
allowed = set(sys.stdlib_module_names) | {"yaml"}
for path in sys.argv[1:]:
    try:
        tree = ast.parse(open(path, encoding="utf-8").read(), path)
    except SyntaxError as e:
        print(f"{path}: Python syntax error: {e}")
        continue
    for node in ast.walk(tree):
        names = []
        if isinstance(node, ast.Import):
            names = [a.name for a in node.names]
        elif isinstance(node, ast.ImportFrom) and node.level == 0 and node.module:
            names = [node.module]
        for n in names:
            top = n.split(".")[0]
            if top in ("unittest", "pytest", "doctest"):
                print(f"{path}: imports {top}; tests are bats only.")
            elif top not in allowed:
                print(f"{path}: imports {top}; only the standard library and yaml are allowed.")
PY
)
  fi
fi

# 7. Images: a pinned ubuntu release, the same for the sandbox and the proxy.
tags=()
for f in Dockerfile proxy/Dockerfile; do
  [[ -f "$f" ]] || continue
  from="$(grep -m1 -iE '^FROM[[:space:]]' "$f" | awk '{print $2}')"
  if [[ "$from" =~ ^ubuntu:[0-9]{2}\.[0-9]{2}$ ]]; then
    tags+=("$f=$from")
  else
    fail "$f: the base image must be a pinned ubuntu release (ubuntu:YY.MM), not '$from'."
  fi
done
if (( ${#tags[@]} == 2 )) && [[ "${tags[0]#*=}" != "${tags[1]#*=}" ]]; then
  fail "proxy/Dockerfile and Dockerfile must use the same ubuntu tag (${tags[*]})."
fi

# 8. compose.yaml: project name, workspace mount, and no way around the
#    network boundary (no privilege, capabilities, host network or socket).
if [[ -f compose.yaml ]]; then
  grep -qE '^name:[[:space:]]*ci-sandbox[[:space:]]*$' compose.yaml || fail "compose.yaml must set the project name: name: ci-sandbox."
  # Decision 0040: /__w/1/s is a container-local copy; the host workspace mounts read-only at /__w/_ci/source.
  grep -qE ':/__w/1/s([:[:space:]"]|$)' compose.yaml && fail "compose.yaml must not bind-mount anything at /__w/1/s: it is a per-job copy of the workspace (decision 0040)."
  grep -E ':/__w/_ci/source' compose.yaml | grep -qvE ':/__w/_ci/source:ro' && fail "compose.yaml must mount the workspace at /__w/_ci/source read-only (:ro) (decision 0040)."
  for bad in 'privileged:[[:space:]]*true' 'cap_add' 'NET_ADMIN' 'NET_RAW' 'network_mode' 'docker\.sock'; do
    grep -qE "$bad" compose.yaml && fail "compose.yaml must not contain '$bad': the sandbox gets no privilege, capabilities, host network or Docker socket."
  done
fi

# 9. The sandbox's own code never installs or fetches anything: every file under
# sandbox/, and the host-side runner bin/run-pipeline.py (decision 0039).
for f in "${files[@]}"; do
  [[ "$f" == sandbox/* || "$f" == bin/run-pipeline.py ]] || continue
  if grep -nE 'apt-get|apt install|dpkg -i|pip3? install|"pip3?", *"install"|npm (install|i )|curl |wget |snap install' "$f" >/dev/null; then
    fail "$f installs or fetches software; the sandbox's own code must not (user steps may, with sudo)."
  fi
done

# 10. No secrets anywhere in the repository.
secret_re='-----BEGIN [A-Z ]*PRIVATE KEY-----|AKIA[0-9A-Z]{16}|gh[pousr]_[A-Za-z0-9]{36}|xox[baprs]-[A-Za-z0-9-]{10,}|sk-ant-[A-Za-z0-9_-]{20,}'
for f in "${files[@]}"; do
  [[ "$f" == pnpm-lock.yaml ]] && continue
  grep -IqE -- "$secret_re" "$f" && fail "$f looks like it contains a secret. No secrets in the repository."
done

# 11. Skills have name (matching their folder) and description frontmatter.
for f in "${files[@]}"; do
  [[ "$f" == .claude/skills/*/SKILL.md ]] || continue
  dir="$(basename "$(dirname "$f")")"
  if [[ "$(head -n1 "$f")" != "---" ]] || ! grep -qxF "name: $dir" "$f" || ! grep -qE '^description: .+' "$f"; then
    fail "$f needs frontmatter with 'name: $dir' and a description."
  fi
done

# 12. Every bats test names its source and what it covers.
for f in "${files[@]}"; do
  [[ "$f" == tests/*-test.bats ]] || continue
  grep -qE '^# Requirement: ' "$f" || fail "$f needs a '# Requirement:' line naming the requirement's source."
  grep -qE '^# Covers: ' "$f" || fail "$f needs a '# Covers:' line listing the artifacts it covers."
done

# 13. Example and fixture steps call a script file; no inline bash (decision
#     0057, interfaces section 12). Unlike the rules above, this one also reads
#     tests/fixtures/. A file that tests rejection or unexpanded input opts out
#     with "# conventions: inline-bash (<reason>)". Invalid YAML is skipped: a
#     fixture may be invalid on purpose.
step_files=()
while IFS= read -r f; do
  [[ -f "$f" ]] && step_files+=("$f")
done < <(
  if git rev-parse --git-dir >/dev/null 2>&1; then
    { git ls-files -z -- examples tests/fixtures; git ls-files --others --exclude-standard -z -- examples tests/fixtures; } | tr '\0' '\n'
  else
    find examples tests/fixtures -type f 2>/dev/null
  fi | grep -E '^(examples|tests/fixtures)/.*\.ya?ml$' | sort -u || true
)
if (( ${#step_files[@]} > 0 )); then
  py="$(command -v python3 || true)"
  # -P, not -I: yaml may be in the user's site-packages, which -I hides.
  if [[ -z "$py" ]] || ! "$py" -P -c 'import yaml' 2>/dev/null; then
    notes+=("python3 with yaml is not installed, so the no-inline-bash rule (decision 0057) is NOT VERIFIED")
  else
    while IFS= read -r line; do
      [[ -n "$line" ]] && fail "$line"
    done < <("$py" -P - "${step_files[@]}" <<'PY'
import os, re, shlex, sys
import yaml

ROOT = os.path.realpath(os.getcwd())
EXEMPT = re.compile(r"^[ \t]*#[ \t]*conventions:[ \t]*inline-bash\b(.*)$", re.M)
# An ADO macro is $(Name): a dotted name, or one with a capital letter, as ADO's
# own variables are. All-lowercase $(date) is shell command substitution.
MACRO = re.compile(r"\$\((?=[A-Za-z0-9_.]*[A-Z.])[A-Za-z_][A-Za-z0-9_.]*\)")
PREFIXES = ("$(Build.SourcesDirectory)/", "$(System.DefaultWorkingDirectory)/")
FORBIDDEN = [(";", "';'"), ("&", "'&' or '&&'"), ("|", "'|' or '||'"), ("<", "'<'"), (">", "'>'"), ("`", "a backquote")]

def step_lists(node, path):
    """Yields (path, list) for a top-level list (a step list) and every steps: list."""
    if isinstance(node, list):
        if path == "":
            path = "steps"
            yield path, node
        for i, item in enumerate(node):
            yield from step_lists(item, f"{path}[{i}]")
    elif isinstance(node, dict):
        for key, value in node.items():
            sub = f"{path}.{key}" if path else str(key)
            if key == "steps" and isinstance(value, list):
                yield sub, value
                for i, item in enumerate(value):
                    yield from step_lists(item, f"{sub}[{i}]")
            else:
                yield from step_lists(value, sub)

def problem(body):
    if not isinstance(body, str):
        return "the body isn't a string"
    body = body.strip()
    if not body:
        return "the body is empty; it must call a script file"
    if "\n" in body:
        return "the body is more than one line; put the logic in a script file"
    for ch, name in FORBIDDEN:
        if ch in body:
            return f"the body holds {name}; put the logic in a script file"
    if "$(" in MACRO.sub("", body):
        return "the body holds '$(' command substitution (only ADO macros $(Name) are allowed); put the logic in a script file"
    try:
        words = shlex.split(body)
    except ValueError:
        return "the body has unbalanced quotes"
    first = words[0]
    for p in PREFIXES:
        if first.startswith(p):
            first = first[len(p):]
            break
    if "/" not in first:
        return f"the first word '{first}' is a command, not a script path; call a script file (for example ./examples/hello.sh)"
    if os.path.isabs(first):
        return f"'{first}' is an absolute path; give the script's path from the repository root"
    real = os.path.realpath(os.path.join(ROOT, first))
    if os.path.relpath(real, ROOT).startswith(".."):
        return f"'{first}' leaves the repository"
    if os.path.isdir(real):
        return f"'{first}' names a folder, not a script file"
    if not os.path.isfile(real):
        return f"'{first}' calls a script that doesn't exist in the repository"
    return None

for path in sys.argv[1:]:
    try:
        with open(path, encoding="utf-8") as fh:
            source = fh.read()
    except (OSError, UnicodeDecodeError):
        continue
    m = EXEMPT.search(source)
    if m:
        if not re.match(r"^[ \t]*\(.*\S.*\)[ \t]*$", m.group(1)):
            print(f"{path}: the '# conventions: inline-bash (<reason>)' line needs a reason in parentheses (decision 0057).")
        continue
    try:
        doc = yaml.safe_load(source)
    except yaml.YAMLError:
        continue
    for where, steps in step_lists(doc, ""):
        for i, step in enumerate(steps):
            if not isinstance(step, dict):
                continue
            for kind in ("bash", "script"):
                if kind not in step:
                    continue
                reason = problem(step[kind])
                if reason:
                    name = step.get("displayName") or step.get("name") or "(no displayName)"
                    print(f"{path}: step {where}[{i}] ({name}), {kind}: {reason} (decision 0057).")
PY
)
  fi
fi

if (( hook == 1 )); then
  for n in "${notes[@]+"${notes[@]}"}"; do echo "NOTE: $n" >&2; done
  (( ${#problems[@]} == 0 )) && exit 0
  printf '%s' "$input" | grep -q '"stop_hook_active"[[:space:]]*:[[:space:]]*true' && exit 0
  printf 'FAIL: %s\n' "${problems[@]}" >&2
  echo "check-conventions: fix these before finishing (decision 0036)." >&2
  exit 2
fi

for n in "${notes[@]+"${notes[@]}"}"; do fail "$n"; done
if (( ${#problems[@]} > 0 )); then
  printf 'FAIL: %s\n' "${problems[@]}" >&2
  echo "check-conventions: ${#problems[@]} problem(s) found." >&2
  exit 1
fi
echo "check-conventions: OK"
