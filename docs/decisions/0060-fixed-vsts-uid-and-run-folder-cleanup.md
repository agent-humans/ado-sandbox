# 0060. `vsts` has the fixed UID and GID 1001; the wrapper cleans run folders

- **Date:** 2026-12-13
- **Area:** sandbox
- **Deciders:** Repository owner
- **Supersedes:** none

## Context

Each job writes its `/__w/1/a` into the run folder on the host ([0053](0053-run-folders-grouped-by-repository.md)). On Linux hosts, those files keep the UID and GID they were written with. The sandbox-image spec asked whether `vsts` should have a fixed UID and GID, like hosted agents, or one matched to the host user at run time. The owner answered on 2026-12-13.

## Decision

1. **`vsts` has UID 1001 and GID 1001,** set when the image is built, as on Microsoft-hosted agents. Nothing remaps them at run time.
2. **`run-sandbox clean` removes run folders.** Because files a job writes are owned by UID 1001, the owner may not be able to delete old run folders on a Linux host. The wrapper's `clean` command removes them, using a throwaway container for anything the host user can't delete. Nothing is deleted automatically ([0053](0053-run-folders-grouped-by-repository.md) still holds).

## Consequences

- Steps see the same user IDs as on a hosted agent, and the image doesn't depend on the host.
- On Linux hosts, run folders hold files the host user doesn't own; `run-sandbox clean` is the supported way to delete them. On Docker Desktop and Colima, file ownership is mapped, and `clean` removes them on the host.
- The cleanup container runs as root, with no network, and mounts only the folder being removed.

## Alternatives considered

- **Match `vsts` to the host user at run time.** Not chosen by the owner: it differs from hosted agents, and needs a step at every container start.
- **Tell users to run `sudo rm -rf`.** Not chosen: it needs host root, and a mistyped path is dangerous.

## Status history

<!-- Append only. Add a new line for each status change; never edit lines above. -->

- 2026-12-13: Accepted
