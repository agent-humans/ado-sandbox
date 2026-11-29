---
name: customize-toolchain
description: How the sandbox toolchain is defined and changed in ci-sandbox. Use before editing the Dockerfile, adding or changing a build arg or tool, building a derived image (FROM ci-sandbox), or deciding whether software belongs in the image or in a runtime install with sudo (allowlisted hosts or --packages).
---

# Customizing the toolchain

Binding rules, moved out of `AGENTS.md` by decision [0028](../../../docs/decisions/0028-agents-md-index-under-100-lines.md). If anything here disagrees with `AGENTS.md`, `AGENTS.md` wins. Changes to the `Dockerfile` are artifacts, so follow the [test-first skill](../test-first/SKILL.md) too.

## Toolchain customization

The `Dockerfile` is the single place where the toolchain is defined. Users customize the sandbox by changing it, so keep it easy to read and edit. The image build has normal network access. The allowlist applies only at runtime.

**Base layer (always installed).** This is what the sandbox itself needs, plus what most pipelines expect:

- `bash`, `coreutils`, `sudo`, `git`, `jq`, `curl`, `wget`, `unzip`, `zip`, `ca-certificates`, `python3` with `pyyaml`

**Optional tools, behind build args.** Each one is off by default, and is enabled like this:

```bash
docker build --build-arg INSTALL_PWSH=true --build-arg INSTALL_NODE=true -t ci-sandbox .
```

| Build arg | Installs |
| --- | --- |
| `INSTALL_PWSH` | PowerShell 7 (`pwsh`) |
| `INSTALL_AZCLI` | Azure CLI |
| `INSTALL_NODE` | Node.js LTS (`NODE_VERSION` picks the major version) |
| `INSTALL_DOTNET` | .NET SDK (`DOTNET_VERSION` picks the version) |
| `EXTRA_APT_PACKAGES` | A space-separated list of extra apt packages |

**User section.** The Dockerfile ends with a clearly marked block where users add their own tools:

```dockerfile
# ---- Custom toolchain: add your own tools below this line ----
```

Keep it after the base and optional layers, so editing it doesn't invalidate the cached layers above.

**Derived images.** It must also work to customize without editing this repository, by starting another Dockerfile with `FROM ci-sandbox`. `run-sandbox` takes an `--image <name>` option to run such an image, still behind the proxy.

## Rules for Dockerfile changes

- Every new tool goes in through a build arg or the user section, never through a runtime install in `sandbox/` scripts or `bin/run-pipeline.py`.
- Each optional layer cleans the apt lists (`rm -rf /var/lib/apt/lists/*`) in the same `RUN` command.
- Document each new build arg in the table above and in the README.
- **Both architectures** ([0046](../../../docs/decisions/0046-native-builds-amd64-arm64.md)): the image is built natively on the host, so every layer must work on `linux/amd64` and `linux/arm64`. Choose architecture-specific downloads with Docker's `TARGETARCH` build argument. When a tool has no build for the architecture, fail the build with a message naming the tool and the architecture.

## Tools that ignore the proxy variables

The image sets `HTTP_PROXY`, `HTTPS_PROXY` and `NO_PROXY` (both cases), and configures apt and git. Most tools follow the variables. Some don't, and the image doesn't preconfigure them ([0042](../../../docs/decisions/0042-proxy-unaware-tools-documented.md)). A pipeline, or the Dockerfile's custom section, configures them like this, with the proxy's host and port taken from `HTTPS_PROXY`:

| Tool | How to point it at the proxy |
| --- | --- |
| Java, Maven | `JAVA_TOOL_OPTIONS` or `MAVEN_OPTS` with `-Dhttps.proxyHost=<host> -Dhttps.proxyPort=<port>` (and the `http.` pair), or a `<proxy>` entry in `~/.m2/settings.xml` |
| Gradle | `systemProp.https.proxyHost` and `systemProp.https.proxyPort` (and the `http.` pair) in `~/.gradle/gradle.properties` |
| npm, pip, Go, .NET | Follow `HTTPS_PROXY`. npm also accepts `npm config set proxy` and `https-proxy` |

Preconfigure a tool in the image only when a real pipeline needs it, and write the test first: the tool reaches an allowlisted host through the proxy, and is blocked for any other host.

## Installing software at runtime with sudo

Because the step user has passwordless sudo, scripts can install software during a run, from either of these sources:

- **Allowlisted hosts.** For example, uncomment `archive.ubuntu.com` and `security.ubuntu.com` in the allowlist, and `sudo apt-get update && sudo apt-get install <pkg>` works through the proxy.
- **Local files.** `run-sandbox` takes a `--packages <dir>` option that mounts a host directory read-only at `/packages`. Scripts can then use `sudo dpkg -i /packages/foo.deb`, or `pip install --no-index --find-links /packages ...`.

Software installed at runtime lasts only for that job. Every job runs in a fresh container from a clean image ([0038](../../../docs/decisions/0038-fresh-container-per-job.md)), so a later job must install it again, as on hosted agents. For tools that every run needs, add them to the Dockerfile instead.
