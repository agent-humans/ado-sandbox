#!/usr/bin/env bash
# Exports the ADO predefined variables of a hosted Linux agent (interfaces §3).
# Sourced by entrypoint.sh; job-scoped variables are set by the job runner.
set -euo pipefail

case "$(uname -m)" in
  x86_64 | amd64) AGENT_OSARCHITECTURE=X64 ;;
  aarch64 | arm64) AGENT_OSARCHITECTURE=ARM64 ;;
  *) AGENT_OSARCHITECTURE="$(uname -m)" ;;
esac

export AGENT_OSARCHITECTURE
export TF_BUILD=True
export AGENT_OS=Linux
export AGENT_NAME=ci-sandbox
export AGENT_TEMPDIRECTORY=/__w/_temp
export AGENT_TOOLSDIRECTORY=/opt/hostedtoolcache
export AGENT_WORKFOLDER=/__w
export BUILD_SOURCESDIRECTORY=/__w/1/s
export BUILD_REPOSITORY_LOCALPATH=/__w/1/s
export BUILD_ARTIFACTSTAGINGDIRECTORY=/__w/1/a
export BUILD_STAGINGDIRECTORY=/__w/1/a
export BUILD_BINARIESDIRECTORY=/__w/1/b
export BUILD_BUILDID=1
export BUILD_REASON=Manual
export SYSTEM_DEFAULTWORKINGDIRECTORY=/__w/1/s
export SYSTEM_TEAMPROJECT=ci-sandbox
# Never contacted: .invalid can't resolve.
export SYSTEM_COLLECTIONURI=https://dev.azure.invalid/
