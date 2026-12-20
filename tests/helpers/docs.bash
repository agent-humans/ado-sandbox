# Builds a minimal repository that scripts/check-docs.sh accepts, for the
# docs tests. Call make_docs_repo from setup(); it sets $T to the repo root.
# There is no docs/progress.md, docs/session-log.md or docs/failures.md: they
# were retired by decision 0033 (shared-files spec).

make_docs_repo() {
  T="$(make_repo scripts/check-docs.sh scripts/docs-stale-terms.txt .claude/hooks/docs-hook.sh)"
  if [[ -f "$REPO_ROOT/scripts/gen-registries.sh" ]]; then
    cp "$REPO_ROOT/scripts/gen-registries.sh" "$T/scripts/gen-registries.sh"
  fi
  mkdir -p "$T/docs/decisions" "$T/.claude/skills/demo"
  cat > "$T/AGENTS.md" <<'EOF'
# AGENTS.md

| Doc | Covers |
| --- | --- |
| [docs/architecture.md](docs/architecture.md) | Design |
| [docs/decisions/](docs/decisions/README.md) | Records |

Skills: [demo](.claude/skills/demo/SKILL.md)
EOF
  printf '# CLAUDE.md\n\n@AGENTS.md\n' > "$T/CLAUDE.md"
  printf '# Architecture\n\nSee [AGENTS.md](../AGENTS.md).\n' > "$T/docs/architecture.md"
  printf -- '---\nname: demo\ndescription: demo\n---\n\n# Demo\n' > "$T/.claude/skills/demo/SKILL.md"
  cat > "$T/docs/decisions/0001-first.md" <<'EOF'
# 0001. First

- **Date:** 2026-01-01
- **Area:** docs

## Status history

- 2026-01-01: Accepted
EOF
  printf '# Decisions\n\n| # | Decision |\n| --- | --- |\n| [0001](0001-first.md) | First |\n' > "$T/docs/decisions/README.md"
}

check_docs() { bash "$T/scripts/check-docs.sh" "$@"; }

# commit_all [message]: commits everything in $T, making it a git repository
# first if needed.
commit_all() {
  [[ -d "$T/.git" ]] || git -C "$T" init -q -b main
  git -C "$T" add -A
  git -C "$T" -c user.name=t -c user.email=t@t commit -qm "${1:-base}"
}
