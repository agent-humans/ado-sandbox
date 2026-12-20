# Which host folder is the workspace?

`docs/architecture.md` §10, question 1: is the workspace the git repository of the current directory, the git repository of the pipeline file, the current directory, or a `--workspace` option? The default `<repo>` name for run folders depends on it ([0053](../decisions/0053-run-folders-grouped-by-repository.md)). It blocks the wrappers (host-wrapper spec, Open), not the sandbox image or the network steps.
