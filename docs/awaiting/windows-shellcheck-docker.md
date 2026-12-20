# Install ShellCheck and start Docker on the Windows machine

Install ShellCheck 0.10+ on the Windows machine (decision [0035](../decisions/0035-shellcheck-on-the-host.md); done on the Mac), for example with `winget install koalaman.shellcheck` or `scoop install shellcheck`. Start Docker there too: every sandbox test needs it, and the daemon wasn't running at the last check.
