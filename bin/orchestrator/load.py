"""Loading the runner's inputs: the YAML file, --var-file files and the
--connections mapping file (interfaces §5 and §13.2).

Only yaml.SafeLoader is used, so tags that construct Python objects are
refused. Scalars follow YAML 1.2's core schema, as ADO reads them: only
true/false are booleans (`on:` stays a key, `yes` stays a string), and dates
and sexagesimal numbers stay strings. A key given twice in one mapping is an
error, not a silent last-wins.
"""

import re
from typing import Any

import yaml


class UsageError(Exception):
    """A usage error: exit 2 with `run-pipeline: <message>` (interfaces §4)."""


class YamlProblem(Exception):
    """Unparsable YAML: the plan's `yaml-error`, exit 3."""


class _Loader(yaml.SafeLoader):
    """SafeLoader with YAML 1.2 core scalars and duplicate keys refused."""

    def construct_mapping(self, node: yaml.Node, deep: bool = False) -> dict[Any, Any]:
        if isinstance(node, yaml.MappingNode):
            seen: dict[Any, int] = {}
            for key_node, _ in node.value:
                if key_node.tag == "tag:yaml.org,2002:merge":
                    continue
                key = self.construct_object(key_node, deep=True)
                try:
                    first = seen.get(key)
                except TypeError:
                    continue
                if first is not None:
                    raise yaml.constructor.ConstructorError(
                        "while constructing a mapping",
                        node.start_mark,
                        f"duplicate key '{key}' (first given on line {first})",
                        key_node.start_mark,
                    )
                seen[key] = key_node.start_mark.line + 1
        return super().construct_mapping(node, deep=deep)


_Loader.yaml_implicit_resolvers = {}
for _tag, _pattern, _first in (
    ("tag:yaml.org,2002:bool", r"^(?:true|True|TRUE|false|False|FALSE)$", "tTfF"),
    ("tag:yaml.org,2002:int", r"^(?:[-+]?(?:0|[1-9][0-9]*)|0x[0-9a-fA-F]+)$", "-+0123456789"),
    (
        "tag:yaml.org,2002:float",
        r"^(?:[-+]?(?:\.[0-9]+|[0-9]+\.[0-9]*)(?:[eE][-+]?[0-9]+)?"
        r"|[-+]?[0-9]+[eE][-+]?[0-9]+|[-+]?\.(?:inf|Inf|INF)|\.(?:nan|NaN|NAN))$",
        "-+0123456789.",
    ),
    ("tag:yaml.org,2002:null", r"^(?:~|null|Null|NULL|)$", ["~", "n", "N", ""]),
    ("tag:yaml.org,2002:merge", r"^(?:<<)$", "<"),
):
    _Loader.add_implicit_resolver(_tag, re.compile(_pattern), list(_first))


def _problem(e: yaml.YAMLError) -> str:
    if isinstance(e, yaml.MarkedYAMLError):
        parts = []
        if e.problem_mark is not None:
            parts.append(f"invalid YAML at line {e.problem_mark.line + 1}, column {e.problem_mark.column + 1}: {e.problem}")
        else:
            parts.append(f"invalid YAML: {e.problem}")
        if e.context and e.context_mark is not None:
            parts.append(f"{e.context} at line {e.context_mark.line + 1}")
        return "; ".join(parts)
    return f"invalid YAML: {e}"


def read_text(path: str, what: str) -> str:
    """Reads a UTF-8 text file; a missing or unreadable file is a usage error."""
    try:
        with open(path, "rb") as f:
            data = f.read()
    except FileNotFoundError:
        raise UsageError(f"{what} not found: {path}") from None
    except IsADirectoryError:
        raise UsageError(f"{what} is a folder, not a file: {path}") from None
    except OSError as e:
        raise UsageError(f"{what} can't be read: {path}: {e.strerror}") from None
    if data.startswith(b"\xef\xbb\xbf"):
        data = data[3:]
    try:
        return data.decode("utf-8")
    except UnicodeDecodeError as e:
        raise YamlProblem(f"{what} isn't UTF-8 text (byte {e.start})") from None


def parse_yaml(text: str) -> Any:
    """Parses one YAML document; raises YamlProblem with the line number."""
    try:
        return yaml.load(text, Loader=_Loader)  # noqa: S506 - _Loader is a SafeLoader
    except yaml.YAMLError as e:
        raise YamlProblem(_problem(e)) from None


def scalar_text(value: Any) -> str | None:
    """A variable value as ADO sees it, or None for a value that isn't a scalar."""
    if value is None:
        return ""
    if isinstance(value, bool):
        return "True" if value else "False"
    if isinstance(value, (str, int, float)):
        return str(value)
    return None


def read_var_file(path: str) -> dict[str, str]:
    """A --var-file: a YAML mapping of NAME: value (interfaces §2)."""
    try:
        doc = parse_yaml(read_text(path, "--var-file"))
    except YamlProblem as e:
        raise UsageError(f"--var-file {path}: {e}") from None
    if doc is None:
        return {}
    if not isinstance(doc, dict):
        raise UsageError(f"--var-file {path} must be a YAML mapping of NAME: value")
    out: dict[str, str] = {}
    for k, v in doc.items():
        text = scalar_text(v)
        if not isinstance(k, str) or not k or text is None:
            raise UsageError(f"--var-file {path}: '{k}' must be a name with a scalar value")
        out[k] = text
    return out


def read_mapping_lines(path: str) -> list[tuple[int, str]]:
    """The --connections mapping file's lines that aren't comments or blank,
    with their line numbers (interfaces §13.2). CRLF reads the same as LF."""
    try:
        text = read_text(path, "--connections mapping file")
    except YamlProblem as e:
        raise UsageError(f"--connections mapping file {path}: {e}") from None
    out = []
    for n, line in enumerate(text.split("\n"), start=1):
        line = line.removesuffix("\r")
        if line.startswith("#") or not line.strip():
            continue
        out.append((n, line))
    return out
