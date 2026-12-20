# The ci-sandbox image: a stand-in for a Microsoft-hosted Ubuntu agent
# (docs/architecture.md §4.1, docs/specs/sandbox-image.md).
#
#   docker build -t ci-sandbox .
#   docker build --build-arg INSTALL_NODE=true -t ci-sandbox .
#
# The build has normal network access; the allowlist applies only to runs.
# Layers are ordered for caching: edit the custom section at the end.

# Latest Ubuntu LTS, pinned (HR4, decision 0003). Bump it on purpose.
FROM ubuntu:26.04

# ---- 1. Base packages ----
ARG DEBIAN_FRONTEND=noninteractive
RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      bash coreutils sudo git jq curl wget zip unzip ca-certificates python3 python3-yaml \
 && rm -rf /var/lib/apt/lists/*

# ---- 2. Agent user: vsts, UID and GID 1001, passwordless sudo (HR7, decisions 0004, 0060) ----
# A user or group that already has ID 1001 is removed (or, for a group that is
# another user's primary group, renumbered). The build fails if vsts doesn't
# end up with exactly 1001:1001.
RUN set -eu; \
    user="$(getent passwd 1001 | cut -d: -f1)"; \
    if [ -n "$user" ] && [ "$user" != vsts ]; then userdel --remove "$user" 2>/dev/null || userdel "$user"; fi; \
    group="$(getent group 1001 | cut -d: -f1)"; \
    if [ -n "$group" ] && [ "$group" != vsts ] && ! groupdel "$group" 2>/dev/null; then \
      gid=2001; while getent group "$gid" >/dev/null; do gid=$((gid + 1)); done; \
      groupmod --gid "$gid" "$group"; \
    fi; \
    groupadd --gid 1001 vsts; \
    useradd --uid 1001 --gid 1001 --create-home --shell /bin/bash vsts; \
    if [ "$(id -u vsts)" != 1001 ] || [ "$(id -g vsts)" != 1001 ]; then \
      echo "Dockerfile: vsts must have UID and GID 1001, got $(id vsts)" >&2; exit 1; \
    fi; \
    echo 'vsts ALL=(ALL) NOPASSWD: ALL' > /etc/sudoers.d/vsts; \
    chmod 0440 /etc/sudoers.d/vsts; \
    mkdir -p /__w/1/s /__w/1/a /__w/1/b /__w/_temp /__w/_ci/source /__w/_ci/job /opt/hostedtoolcache; \
    chown vsts:vsts /__w/1/s /__w/1/a /__w/1/b /__w/_temp /__w/_ci/job /opt/hostedtoolcache; \
    visudo -c

# ---- 3. Optional tools, behind build args (interfaces §11; installers: toolchain-args) ----
ARG INSTALL_PWSH=false
ARG INSTALL_AZCLI=false
ARG INSTALL_NODE=false
ARG NODE_VERSION=
ARG INSTALL_DOTNET=false
ARG DOTNET_VERSION=
ARG EXTRA_APT_PACKAGES=
ARG TARGETARCH
COPY sandbox/toolchain/ /tmp/toolchain/
RUN if [ -f /tmp/toolchain/install-optional.sh ]; then \
      INSTALL_PWSH="$INSTALL_PWSH" INSTALL_AZCLI="$INSTALL_AZCLI" INSTALL_NODE="$INSTALL_NODE" \
      NODE_VERSION="$NODE_VERSION" INSTALL_DOTNET="$INSTALL_DOTNET" DOTNET_VERSION="$DOTNET_VERSION" \
      EXTRA_APT_PACKAGES="$EXTRA_APT_PACKAGES" TARGETARCH="${TARGETARCH:-$(dpkg --print-architecture)}" \
      bash /tmp/toolchain/install-optional.sh; fi \
 && rm -rf /tmp/toolchain /var/lib/apt/lists/*

# ---- 4. Proxy settings: every run reaches the network only through the egress proxy ----
# Environment variables (both cases), apt, the system gitconfig, and sudo
# keeping the variables and PATH (docs/network.md). No CA certificate is added:
# the proxy never decrypts TLS (decision 0007).
ENV HTTP_PROXY=http://proxy:3128 \
    HTTPS_PROXY=http://proxy:3128 \
    NO_PROXY=localhost,127.0.0.1,::1 \
    http_proxy=http://proxy:3128 \
    https_proxy=http://proxy:3128 \
    no_proxy=localhost,127.0.0.1,::1
RUN printf '%s\n' 'Acquire::http::Proxy "http://proxy:3128";' 'Acquire::https::Proxy "http://proxy:3128";' \
      > /etc/apt/apt.conf.d/99proxy \
 && git config --system http.proxy http://proxy:3128 \
 && printf '%s\n' \
      'Defaults env_keep += "HTTP_PROXY HTTPS_PROXY NO_PROXY http_proxy https_proxy no_proxy"' \
      'Defaults env_keep += "PATH"' \
      'Defaults !secure_path' \
      > /etc/sudoers.d/proxy \
 && chmod 0440 /etc/sudoers.d/proxy \
 && printf '%s\n' '// Build time only (APT_CONFIG, set by SHELL below): apt reads this file' \
      '// first and, as its main file, again after apt.conf.d, so it wins over 99proxy.' \
      'Dir::Etc::Main "apt.conf.build";' 'Acquire::http::Proxy "DIRECT";' 'Acquire::https::Proxy "DIRECT";' \
      > /etc/apt/apt.conf.build \
 && visudo -c

# ---- 5. Sandbox scripts ----
COPY sandbox/ /opt/ci-sandbox/
RUN find /opt/ci-sandbox -type f -name '*.sh' -exec chmod 0755 {} + \
 && chmod 0755 /opt/ci-sandbox/entrypoint.sh
ENTRYPOINT ["/opt/ci-sandbox/entrypoint.sh"]

# RUN lines from here on (and in images built FROM ci-sandbox) run at build
# time, with normal network access, so they skip the run-time proxy above.
SHELL ["/usr/bin/env", "-u", "HTTP_PROXY", "-u", "HTTPS_PROXY", "-u", "NO_PROXY", "-u", "http_proxy", "-u", "https_proxy", "-u", "no_proxy", "APT_CONFIG=/etc/apt/apt.conf.build", "GIT_CONFIG_NOSYSTEM=1", "/bin/sh", "-c"]

# ---- 6. Custom toolchain ----
# ---- Custom toolchain: add your own tools below this line ----
# For example:
#   RUN apt-get update && apt-get install -y --no-install-recommends make \
#    && rm -rf /var/lib/apt/lists/*
