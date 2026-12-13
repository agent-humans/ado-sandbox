# Toolchain args

Status: Draft   Wave: 2   Depends on: sandbox-image, interfaces §11

## Goal

Make each optional build arg install its tool: `INSTALL_PWSH`, `INSTALL_AZCLI`, `INSTALL_NODE`, `INSTALL_DOTNET` and `EXTRA_APT_PACKAGES`, through the hook the `Dockerfile` already calls (interfaces §11), on amd64 and arm64 hosts, and document them in the README. This is architecture §11 step 8.

## Scope

In:

- `sandbox/toolchain/install-optional.sh` and one installer per tool, each cleaning apt lists in the same step.
- Validating the arg values and the architecture.
- The README's build-arg documentation.

Out: the `Dockerfile` itself, its args and hook call (sandbox-image); proxy settings for tools that ignore `HTTP_PROXY`, which are documented in the customize-toolchain skill and preconfigured only when a real pipeline needs it ([0042](../decisions/0042-proxy-unaware-tools-documented.md)).

## Owns

- `sandbox/toolchain/*.sh`
- `tests/toolchain-test.bats`
- `README.md`

## Interface

- The hook contract, the args, their defaults and the error message format: interfaces §11.
- Installers run as root at build time, with normal network access; nothing they install is fetched at run time.

## Acceptance

1. With every arg at its default, the image has no `pwsh`, `az`, `node` or `dotnet`, and builds as fast as without the hook (no installer downloads).
2. `INSTALL_PWSH=true` gives an image where `pwsh -v` prints PowerShell 7.
3. `INSTALL_AZCLI=true` gives an image where `az version` succeeds.
4. `INSTALL_NODE=true` gives an image where `node -v` matches `NODE_VERSION`'s major version.
5. `INSTALL_DOTNET=true` gives an image where `dotnet --list-sdks` lists `DOTNET_VERSION`.
6. `EXTRA_APT_PACKAGES="tree zstd"` gives an image with both installed.
7. All args `true` at once builds (verify-change item 4).
8. An arg value other than `true` or `false` fails the build naming the arg.
9. Each installer leaves `/var/lib/apt/lists/` empty.
10. The tools work for `vsts`, not only for root.
11. Every installer passes `scripts/check-shell.sh`.
12. The README documents each arg, its default and an example `docker build` line, matching interfaces §11.
13. Acceptance 2 to 7 pass on `linux/amd64` and `linux/arm64`, except for a tool that has no arm64 build, which fails as stress case 1 says ([0046](../decisions/0046-native-builds-amd64-arm64.md)).

## Stress cases

1. On arm64, an arg whose tool has no arm64 build fails with `toolchain: <ARG> has no arm64 build`.
2. A misspelled package in `EXTRA_APT_PACKAGES` fails the build with apt's message.
3. `EXTRA_APT_PACKAGES` with extra spaces or newlines installs the same packages.
4. A derived image (`FROM ci-sandbox`) can add tools without these args.
5. Rebuilding with one arg changed reuses the base layer cache.

## Decisions

- [0003](../decisions/0003-pin-latest-ubuntu-lts.md)
- [0004](../decisions/0004-non-root-user-with-sudo.md)
- [0042](../decisions/0042-proxy-unaware-tools-documented.md)
- [0046](../decisions/0046-native-builds-amd64-arm64.md)

## Open

1. **Default versions.** What do `NODE_VERSION` and `DOTNET_VERSION` default to, and are they pinned or "latest LTS at build time"?
2. **The README.** It is a user-facing doc that host-wrapper and pipeline-mode will also want to change. Should it belong to this spec, or to a final docs task?
