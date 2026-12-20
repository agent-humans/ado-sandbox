#!/usr/bin/env bash
# azure-signin.sh: signs in to Azure with a service principal, using bash and
# the az CLI only, no task (decision 0061). The step maps its job's variable
# group values to these four variables through env:, as in ADO:
#   AZURE_TENANT_ID AZURE_CLIENT_ID AZURE_CLIENT_SECRET AZURE_SUBSCRIPTION_ID
# It never prints the secret. Needs an image built with INSTALL_AZCLI=true and
# the Azure sign-in hosts on the allowlist.
set -euo pipefail

missing=()
for v in AZURE_TENANT_ID AZURE_CLIENT_ID AZURE_CLIENT_SECRET AZURE_SUBSCRIPTION_ID; do
  [[ -n "${!v:-}" ]] || missing+=("$v")
done
if (( ${#missing[@]} > 0 )); then
  for v in "${missing[@]}"; do
    echo "azure-signin: $v is not set or is empty" >&2
  done
  exit 1
fi

echo "azure-signin: signing in as $AZURE_CLIENT_ID in tenant $AZURE_TENANT_ID"
az login --service-principal -u "$AZURE_CLIENT_ID" -p "$AZURE_CLIENT_SECRET" --tenant "$AZURE_TENANT_ID" --output none
az account set --subscription "$AZURE_SUBSCRIPTION_ID"
az account show --output table
