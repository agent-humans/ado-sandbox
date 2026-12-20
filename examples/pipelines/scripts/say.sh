#!/usr/bin/env bash
# say.sh <words...>: prints "say: <words>", so a test can find the line.
set -euo pipefail

echo "say: $*"
