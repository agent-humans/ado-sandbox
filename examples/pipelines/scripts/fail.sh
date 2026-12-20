#!/usr/bin/env bash
# fail.sh [code]: a deliberately failing step. Exits with <code> (default 1).
set -euo pipefail

code="${1:-1}"
echo "fail: exiting with $code"
exit "$code"
