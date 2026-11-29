# Builds a minimal repository that scripts/check-docs.sh accepts, for the
# docs tests. Call make_docs_repo from setup(); it sets $T to the repo root.

make_docs_repo() {
  T="$(make_repo scripts/check-docs.sh scripts/docs-stale-terms.txt .claude/hooks/docs-hook.sh)"
  mkdir -p "$T/docs/decisions" "$T/.claude/skills/demo"
  cat > "$T/AGENTS.md" <<'EOF'
# AGENTS.md

| Doc | Covers |
| --- | --- |
| [docs/progress.md](docs/progress.md) | State |
| [docs/session-log.md](docs/session-log.md) | History |
| [docs/failures.md](docs/failures.md) | Failed attempts |
| [docs/architecture.md](docs/architecture.md) | Design |
| [docs/decisions/](docs/decisions/README.md) | Records |

Skills: [demo](.claude/skills/demo/SKILL.md)
EOF
  printf '# CLAUDE.md\n\n@AGENTS.md\n' > "$T/CLAUDE.md"
  printf '# Architecture\n\nSee [AGENTS.md](../AGENTS.md).\n' > "$T/docs/architecture.md"
  printf '# Session log\n\n### Day 1\n\n- Started.\n' > "$T/docs/session-log.md"
  printf '# Failures\n' > "$T/docs/failures.md"
  printf -- '---\nname: demo\ndescription: demo\n---\n\n# Demo\n' > "$T/.claude/skills/demo/SKILL.md"
  cat > "$T/docs/decisions/0001-first.md" <<'EOF'
# 0001. First

## Status history

- 2026-01-01: Accepted
EOF
  printf '# Decisions\n\n| # | Decision |\n| --- | --- |\n| [0001](0001-first.md) | First |\n' > "$T/docs/decisions/README.md"
  printf '# Progress\n\n## Current state\n\nPlanning.\n' > "$T/docs/progress.md"
  # Everything else is older than progress.md, as after a finished session.
  find "$T" -type f -not -path "$T/docs/progress.md" -exec touch -d '2020-01-01 00:00' {} +
  touch -d '2020-01-02 00:00' "$T/docs/progress.md"
}

check_docs() { bash "$T/scripts/check-docs.sh" "$@"; }

# update_progress: updates docs/progress.md as a session's handoff would: new
# text, and a modification time later than anything already written.
update_progress() {
  sleep 1
  echo "Updated." >> "$T/docs/progress.md"
}

# commit_all [message]: commits everything in $T, making it a git repository
# first if needed.
commit_all() {
  [[ -d "$T/.git" ]] || git -C "$T" init -q
  git -C "$T" add -A
  git -C "$T" -c user.name=t -c user.email=t@t commit -qm "${1:-base}"
}
