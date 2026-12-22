#!/usr/bin/env bash
# Users install these files, so a swapped server address would send their sign-in
# to someone else. Fails if a tracked file names a host that is not listed here.
set -euo pipefail
cd "$(dirname "$0")/.."

allowed='^(mcp|clerk|docs)\.priomate\.com$|^priomate\.com$|^github\.com$|^geminicli\.com$|^agent-plugins\.org$'
status=0

# "user@host" and ports stay in the match on purpose: they must not pass as an allowed host.
while IFS= read -r url; do
  host=${url#*://}
  if ! [[ ${host,,} =~ $allowed ]]; then
    echo "Host not allowed: $url"
    status=1
  fi
done < <(git grep -hIoiE "(https?|wss?)://[^/[:space:]\"'\`)>?#\\\\]+" -- ':!scripts/check-hosts.sh' ':!LICENSE' | sort -u)

# Every MCP server entry must point to the one Priomate server.
while IFS= read -r file; do
  jq -e '[.. | objects | (.mcpServers // empty) | .[] | (.url, .httpUrl, .serverUrl) | values]
         | length > 0 and all(. == "https://mcp.priomate.com/mcp")' "$file" >/dev/null || {
    echo "Unexpected MCP server address in $file"
    status=1
  }
  # A local command would run on the user's machine.
  if jq -e '[.. | objects | select(has("command"))] | length > 0' "$file" >/dev/null; then
    echo "Local command in $file"
    status=1
  fi
done < <(git grep -lI '"mcpServers"' -- '*.json')

exit $status
