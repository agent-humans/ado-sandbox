#!/usr/bin/env bash
# Sourced by the entry point for a job mapped to a service connection, after
# copying the workspace and before login.sh (interfaces §13.4, decision 0056).
# Maps the hand-off variables (CI_SANDBOX_CONN_*, interfaces §13.3) to the
# step variables AzureCLI@2 sets with addSpnToEnvironment, and unsets every
# CI_SANDBOX_CONN_* variable except CI_SANDBOX_CONN_NAME and
# CI_SANDBOX_CONN_CERT_PEM, which login.sh uses
# (2026-12-20-env-sh-keeps-login-variables). With no CI_SANDBOX_CONN_NAME, it
# sets no step variable. It defines nothing else in the sourcing shell.
set -euo pipefail

if [[ -n "${CI_SANDBOX_CONN_NAME:-}" ]]; then
  export servicePrincipalId="${CI_SANDBOX_CONN_CLIENT_ID:-}"
  export tenantId="${CI_SANDBOX_CONN_TENANT_ID:-}"
  export subscriptionId="${CI_SANDBOX_CONN_SUBSCRIPTION_ID:-}"
  if [[ -n "${CI_SANDBOX_CONN_CLIENT_SECRET:-}" ]]; then
    export servicePrincipalKey="$CI_SANDBOX_CONN_CLIENT_SECRET"
    unset servicePrincipalCertificatePath
  elif [[ -n "${CI_SANDBOX_CONN_CERT_PEM:-}" ]]; then
    # login.sh writes the PEM here, as vsts, mode 0600: in memory, never under /__w/
    export servicePrincipalCertificatePath=/dev/shm/ci-sandbox-connection/certificate.pem
    unset servicePrincipalKey
  fi
else
  unset CI_SANDBOX_CONN_CERT_PEM
fi

__ci_sandbox_conn_unset() {
  local v
  for v in $(compgen -v CI_SANDBOX_CONN_); do
    case "$v" in
      CI_SANDBOX_CONN_NAME | CI_SANDBOX_CONN_CERT_PEM) ;;
      *) unset "$v" ;;
    esac
  done
}
__ci_sandbox_conn_unset
unset -f __ci_sandbox_conn_unset
