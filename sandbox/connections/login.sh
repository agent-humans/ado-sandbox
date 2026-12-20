#!/usr/bin/env bash
# Signs a mapped job in to az, as vsts, before its first step (interfaces
# §13.4, decision 0056). The entry point runs it after sourcing env.sh, so it
# reads the step variables servicePrincipalId, tenantId, subscriptionId and
# servicePrincipalKey or servicePrincipalCertificatePath, plus
# CI_SANDBOX_CONN_NAME and CI_SANDBOX_CONN_CERT_PEM.
#
# A secret goes to az in a 0600 file under /dev/shm (--password @<file>),
# removed after the sign-in; a certificate is written to
# servicePrincipalCertificatePath, 0600, and kept for the job's steps. Neither
# is ever on a command line or in az's environment.
# Exit codes (interfaces §4): 0 signed in; 4 az missing or the sign-in failed.
# The step variables come from env.sh, which the entry point sources:
# shellcheck disable=SC2154
set -euo pipefail

SHM_DIR=/dev/shm/ci-sandbox-connection
name="${CI_SANDBOX_CONN_NAME:-}"

die() {
  echo "connections: $*" >&2
  exit 4
}

command -v az > /dev/null 2>&1 || die "az is not installed (build the image with INSTALL_AZCLI=true)"
[[ -n "$name" ]] || die "CI_SANDBOX_CONN_NAME is not set, so there is no connection to sign in with"
for v in servicePrincipalId tenantId subscriptionId; do
  [[ -n "${!v:-}" ]] || die "sign-in failed for $name: $v is not set"
done

umask 077
mkdir -p "$SHM_DIR"
[[ -O "$SHM_DIR" && ! -L "$SHM_DIR" ]] || die "sign-in failed for $name: $SHM_DIR is not owned by $(id -un)"
chmod 0700 "$SHM_DIR"

secret_file=""
cleanup() { [[ -z "$secret_file" ]] || rm -f "$secret_file"; }
trap cleanup EXIT

if [[ -n "${servicePrincipalKey:-}" ]]; then
  secret_file="$(mktemp "$SHM_DIR/secret.XXXXXX")"
  printf '%s' "$servicePrincipalKey" > "$secret_file"
  credential=(--password "@$secret_file")
elif [[ -n "${CI_SANDBOX_CONN_CERT_PEM:-}" && "${servicePrincipalCertificatePath:-}" == "$SHM_DIR/"* ]]; then
  rm -f "$servicePrincipalCertificatePath"
  printf '%s' "$CI_SANDBOX_CONN_CERT_PEM" > "$servicePrincipalCertificatePath"
  chmod 0600 "$servicePrincipalCertificatePath"
  credential=(--certificate "$servicePrincipalCertificatePath")
else
  die "sign-in failed for $name: it has neither a client secret nor a certificate"
fi

# masked <text>: the text with every secret value replaced by ***.
masked() {
  local text="$1" line
  [[ -z "${servicePrincipalKey:-}" ]] || text="${text//"$servicePrincipalKey"/***}"
  while IFS= read -r line; do
    [[ -z "$line" ]] || text="${text//"$line"/***}"
  done <<< "${CI_SANDBOX_CONN_CERT_PEM:-}"
  printf '%s' "$text"
}

# az runs without the secrets in its environment.
run_az() {
  env -u servicePrincipalKey -u CI_SANDBOX_CONN_CERT_PEM -u CI_SANDBOX_CONN_CLIENT_SECRET az "$@"
}

errors=""
if ! errors="$(run_az login --service-principal --username "$servicePrincipalId" --tenant "$tenantId" \
  "${credential[@]}" --output none 2>&1 > /dev/null)" ||
  ! errors="$(run_az account set --subscription "$subscriptionId" 2>&1 > /dev/null)"; then
  echo "connections: sign-in failed for $name" >&2
  [[ -z "$errors" ]] || masked "$errors"$'\n' >&2
  exit 4
fi
