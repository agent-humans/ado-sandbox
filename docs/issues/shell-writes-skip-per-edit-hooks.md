# Shell writes skip the per-edit hooks

`AGENTS.md` asks for the Edit and Write tools. A file changed through a shell command gets no per-edit coverage or docs check; the Stop hooks still catch coverage, docs and guard problems. Record every shell write in your session file's "Shell writes".
