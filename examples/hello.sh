#!/usr/bin/env bash
# The smallest example: run-sandbox script ./examples/hello.sh [name...]
# Also the script examples/steps.yml calls.
set -euo pipefail

echo "Hello from ci-sandbox, ${*:-world}!"
echo "Running as $(id -un) in $PWD"
