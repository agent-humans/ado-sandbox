# Hooks check only the folder where the Claude Code session started

The hooks run in `$CLAUDE_PROJECT_DIR`. A session started in the main checkout that edits a worktree gets no per-edit or Stop checks for the worktree, so run the checks there by hand (decision [0031](../decisions/0031-work-in-worktrees-merge-locally.md)), or start the session in the worktree.
