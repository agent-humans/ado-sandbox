#!/usr/bin/env bash
# azure-list-groups.sh: lists the resource groups of the subscription that
# azure-signin.sh, an earlier step in the same job, signed in to.
set -euo pipefail

az group list --output table
