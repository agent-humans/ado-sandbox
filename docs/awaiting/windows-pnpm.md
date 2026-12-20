# Install pnpm on the Windows machine

Decision [0034](../decisions/0034-install-bats-from-github-tags.md): install pnpm 10+ (for example `npm install -g pnpm`), then run `pnpm install --frozen-lockfile`, which downloads from the npm registry and GitHub. Until then no tests can run there, and the Biome Stop hook blocks once per turn. Whether pnpm's bats shim works in Git Bash is still untested.
