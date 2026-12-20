#!/usr/bin/env bash
# set-output.sh <name> <value>: sets an output variable with the ADO logging
# command, for later jobs and stages to read through dependencies.
set -euo pipefail

echo "set-output: $1=$2"
echo "##vso[task.setvariable variable=$1;isOutput=true]$2"
