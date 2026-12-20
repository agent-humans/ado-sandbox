#!/usr/bin/env python3
"""Loads local service connections (interfaces §13, decision 0056).

Usage:
  connections.py check <name>...   exit 0 when every named connection is valid
                                   and the allowlist covers the sign-in hosts;
                                   otherwise exit 4, one "connections:" line
                                   per problem on stderr. Prints nothing on
                                   stdout. No name, or an invalid name: exit 2.
  connections.py export <name>     as check <name>, then prints the hand-off
                                   variables (interfaces §13.3) on stdout as
                                   NUL-separated NAME=value pairs.

A connection is $CI_SANDBOX_CONNECTIONS_DIR/<name>.env, or else
~/.ci-sandbox/connections/<name>.env. It never writes a file, and never shows
a value read from a connection file in a message.
"""

from __future__ import annotations

import os
import re
import stat
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ALLOWLIST = ROOT / "network" / "allowlist.txt"
SIGN_IN_HOSTS = ("login.microsoftonline.com", "management.azure.com")
NAME_RE = re.compile(r"^[A-Za-z0-9][A-Za-z0-9._ -]*$")
REQUIRED = ("TENANT_ID", "CLIENT_ID", "SUBSCRIPTION_ID")
CREDENTIALS = ("CLIENT_SECRET", "CERTIFICATE_PATH")
KNOWN = REQUIRED + CREDENTIALS
USAGE = "usage: connections.py check <name>... | connections.py export <name>"


class Usage(Exception):
    pass


def connections_dir() -> Path:
    configured = os.environ.get("CI_SANDBOX_CONNECTIONS_DIR", "")
    if configured:
        return Path(configured)
    return Path.home() / ".ci-sandbox" / "connections"


def check_name(name: str) -> None:
    if not NAME_RE.match(name):
        raise Usage(
            f"connections: '{name}' is not a valid connection name"
            " (letters, digits, '.', '_', '-' and spaces, starting with a letter or digit)"
        )


def available(folder: Path) -> str:
    try:
        names = sorted(p.name[: -len(".env")] for p in folder.iterdir() if p.name.endswith(".env") and p.is_file())
    except OSError:
        names = []
    return ", ".join(names) if names else "none"


def parse(name: str, path: Path, problems: list[str]) -> dict[str, str] | None:
    """Parses one connection file; adds its problems, without any value."""
    try:
        text = path.read_bytes().decode("utf-8")
    except UnicodeDecodeError:
        problems.append(f"connections: {name}: {path} is not UTF-8 text")
        return None
    except OSError as e:
        problems.append(f"connections: {name}: can't read {path} ({e.strerror})")
        return None
    if "\0" in text:
        problems.append(f"connections: {name}: {path} holds a NUL byte")
        return None
    values: dict[str, str] = {}
    bad = False
    for number, raw in enumerate(text.split("\n"), start=1):
        line = raw[:-1] if raw.endswith("\r") else raw
        if not line.strip() or line.lstrip().startswith("#"):
            continue
        if "=" not in line:
            problems.append(f"connections: {name}: line {number} is not KEY=value")
            bad = True
            continue
        key, value = line.split("=", 1)
        key = key.strip()
        if key not in KNOWN:
            problems.append(
                f"connections: {name}: line {number}: unknown key '{key}'"
                f" (allowed: {', '.join(KNOWN)}; there is no TYPE key: connections are Azure only)"
            )
            bad = True
            continue
        if key in values:
            problems.append(f"connections: {name}: line {number}: {key} is given twice")
            bad = True
            continue
        values[key] = value
    for key in REQUIRED:
        if not values.get(key):
            problems.append(f"connections: {name}: {key} is missing or empty")
            bad = True
    given = [k for k in CREDENTIALS if values.get(k)]
    if len(given) != 1:
        which = "both are set" if len(given) == 2 else "neither is set"
        problems.append(f"connections: {name}: set exactly one of CLIENT_SECRET and CERTIFICATE_PATH ({which})")
        bad = True
    cert = values.get("CERTIFICATE_PATH", "")
    if cert and not bad:
        cert_path = Path(cert)
        if not cert_path.is_absolute():
            problems.append(f"connections: {name}: CERTIFICATE_PATH must be an absolute path")
            bad = True
        elif not cert_path.is_file() or not os.access(cert_path, os.R_OK):
            problems.append(f"connections: {name}: CERTIFICATE_PATH {cert} is not a readable file")
            bad = True
    return None if bad else values


def load(name: str, problems: list[str]) -> dict[str, str] | None:
    folder = connections_dir()
    path = folder / f"{name}.env"
    if not path.is_file():
        problems.append(f"connections: {name}: no connection file {path} (connections there: {available(folder)})")
        return None
    try:
        mode = path.stat().st_mode
        if os.name == "posix" and mode & (stat.S_IRGRP | stat.S_IROTH):
            print(
                f"connections: warning: {path} is readable by other users; run: chmod 600 '{path}'",
                file=sys.stderr,
            )
    except OSError:
        pass
    return parse(name, path, problems)


def allowlist_entries() -> list[str]:
    """The allowlist entries, normalized as interfaces §8 says (lowercase, one trailing dot dropped)."""
    try:
        text = ALLOWLIST.read_text(encoding="utf-8")
    except (OSError, UnicodeDecodeError):
        return []
    entries = []
    for raw in text.splitlines():
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        line = line.lower()
        if line.endswith("."):
            line = line[:-1]
        entries.append(line)
    return entries


def covered(host: str, entries: list[str]) -> bool:
    for entry in entries:
        if entry.startswith("."):
            if host == entry[1:] or host.endswith(entry):
                return True
        elif host == entry:
            return True
    return False


def check(names: list[str]) -> tuple[list[str], dict[str, dict[str, str]]]:
    problems: list[str] = []
    loaded: dict[str, dict[str, str]] = {}
    for name in dict.fromkeys(names):
        values = load(name, problems)
        if values is not None:
            loaded[name] = values
    entries = allowlist_entries()
    for host in SIGN_IN_HOSTS:
        if not covered(host, entries):
            problems.append(
                f"connections: {host} is not on network/allowlist.txt, so az can't sign in."
                f" Add {host} to network/allowlist.txt (the repository owner's decision; it is never added for you)"
            )
    return problems, loaded


def handoff(name: str, values: dict[str, str]) -> list[tuple[str, str]]:
    pairs = [
        ("CI_SANDBOX_CONN_NAME", name),
        ("CI_SANDBOX_CONN_TENANT_ID", values["TENANT_ID"]),
        ("CI_SANDBOX_CONN_CLIENT_ID", values["CLIENT_ID"]),
    ]
    if values.get("CLIENT_SECRET"):
        pairs.append(("CI_SANDBOX_CONN_CLIENT_SECRET", values["CLIENT_SECRET"]))
    else:
        pem = Path(values["CERTIFICATE_PATH"]).read_text(encoding="utf-8")
        pairs.append(("CI_SANDBOX_CONN_CERT_PEM", pem))
    pairs.append(("CI_SANDBOX_CONN_SUBSCRIPTION_ID", values["SUBSCRIPTION_ID"]))
    return pairs


def main(argv: list[str]) -> int:
    if not argv or argv[0] not in ("check", "export"):
        raise Usage(USAGE)
    command, names = argv[0], argv[1:]
    if not names or (command == "export" and len(names) != 1):
        raise Usage(USAGE)
    for name in names:
        check_name(name)
    problems, loaded = check(names)
    if command == "export" and not problems:
        try:
            pairs = handoff(names[0], loaded[names[0]])
        except (OSError, UnicodeDecodeError):
            problems.append(f"connections: {names[0]}: can't read its certificate file as UTF-8 text")
    if problems:
        for line in problems:
            print(line, file=sys.stderr)
        return 4
    if command == "export":
        out = sys.stdout.buffer
        for key, value in pairs:
            out.write(f"{key}={value}".encode() + b"\0")
        out.flush()
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main(sys.argv[1:]))
    except Usage as e:
        print(e, file=sys.stderr)
        sys.exit(2)
