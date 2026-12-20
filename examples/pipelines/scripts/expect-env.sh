#!/usr/bin/env bash
# expect-env.sh <variable> <expected>: fails unless the environment variable
# <variable> holds <expected>. Steps map pipeline variables to it through env:.
set -euo pipefail

name="$1"
want="$2"
got="${!name-}"
if [[ "$got" != "$want" ]]; then
  echo "expect-env: $name is '$got', expected '$want'" >&2
  exit 1
fi
echo "expect-env: $name is '$want'"
