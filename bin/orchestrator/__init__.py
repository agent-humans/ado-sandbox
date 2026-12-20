"""The host-side orchestrator of ci-sandbox (decision 0039).

runner-plan builds the front half: load the input (load.py), validate it
(validate.py) and plan it (plan.py), as docs/specs/interfaces.md §5 says.
pipeline-mode adds orchestrator.pipeline, which runs a valid plan.

This package is `orchestrator`, not `runner`, so it doesn't clash with the job
runner's package in sandbox/runner/.
"""

from dataclasses import dataclass, field
from typing import Any

MODES = ("pipeline", "steps", "script")


@dataclass
class Options:
    """The runner's command line (interfaces §5), as orchestrator.pipeline.run gets it."""

    mode: str
    file: str
    plan: bool = False
    # --var and --var-file values merged in command-line order, later wins.
    # They never go into the plan JSON: they may hold secrets.
    variables: dict[str, str] = field(default_factory=dict)
    var_args: list[str] = field(default_factory=list)
    var_files: list[str] = field(default_factory=list)
    connections: str | None = None
    script_args: list[str] = field(default_factory=list)
    project: str | None = None
    run_dir: str | None = None
    workspace: str | None = None
    image: str | None = None
    packages: str | None = None
    cpus: str | None = None
    memory: str | None = None


class Findings:
    """Collects every error and warning (interfaces §5.1): never only the first."""

    def __init__(self) -> None:
        self.errors: list[dict[str, Any]] = []
        self.warnings: list[dict[str, Any]] = []

    def error(
        self,
        code: str,
        message: str,
        path: str | None = None,
        *,
        stage: str | None = None,
        job: str | None = None,
        step: int | None = None,
        displayName: str | None = None,  # noqa: N803 - the JSON field's name
        key: str | None = None,
    ) -> None:
        self.errors.append(
            {
                "code": code,
                "message": message,
                "path": path,
                "stage": stage,
                "job": job,
                "step": step,
                "displayName": displayName,
                "key": key,
            }
        )

    def ado_only(self, key: str, path: str) -> None:
        """One warning per occurrence of a key that only places a run in ADO (decision 0059)."""
        self.warnings.append(
            {
                "code": "ado-only-key",
                "key": key,
                "path": path,
                "message": f"'{key}' at {path} is accepted but has no effect here: "
                "it only says where or when ADO runs the pipeline",
            }
        )
