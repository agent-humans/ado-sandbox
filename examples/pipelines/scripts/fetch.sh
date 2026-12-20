#!/usr/bin/env bash
# fetch.sh <url>: fetches a URL through the egress proxy. For a host that
# isn't on network/allowlist.txt, the proxy refuses it and the step fails.
set -euo pipefail

echo "fetch: $1"
curl -fsS --max-time 30 -o /dev/null "$1"
echo "fetch: reached $1"
