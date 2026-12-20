#!/usr/bin/env bash
# A step script for the runner-plan fixtures (decision 0057). The plan tests
# never run it; it exists so every fixture step calls a real script file.
set -euo pipefail
echo "ok $*"
