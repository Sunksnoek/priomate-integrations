#!/usr/bin/env bash
# Users install these files, so a swapped server address would send their sign-in
# to someone else. Fails if a tracked file names an address that is not listed here.
# Catches mistakes and makes a swap visible in review; a pull request can still
# change this script, so read the diff.
set -euo pipefail
cd "$(dirname "$0")/.."

server='https://mcp.priomate.com/mcp'
allowed='^https://(mcp|clerk|docs)\.priomate\.com(/|$)|^https://priomate\.com(/|$)|^https://github\.com/Sunksnoek/priomate-integrations$|^https://geminicli\.com/?$|^https://agent-plugins\.org/schemas/'
status=0
bad() { echo "$1"; status=1; }

# -a: a "binary" entry in .gitattributes must not hide a text file.
# "user@host" and ports stay in the match on purpose: they must not pass as an allowed host.
while IFS= read -r url; do
  [[ $url =~ $allowed ]] || bad "Address not allowed: $url"
done < <(git grep -haoiE "(https?|wss?)://[^[:space:]\"'\`<>)\\\\]+" -- ':!scripts/check-hosts.sh' ':!LICENSE' ':!*.png' | sed 's/[.,;:]*$//' | sort -u)

# One-click links carry the server address as Base64.
while IFS= read -r config; do
  decoded=$(printf %s "${config#*config=}" | sed 's/%3D/=/gi; s/%2B/+/gi; s/%2F/\//gi' | base64 -d 2>/dev/null) || decoded=''
  jq -e --arg s "$server" '. == {url: $s}' <<<"$decoded" >/dev/null 2>&1 || bad "Unexpected install link: $config"
done < <(git grep -haoiE "config=[^[:space:]\"'\`<>)&]*" -- ':!scripts/check-hosts.sh')

while IFS= read -r -d '' file; do
  # A local command would run on the user's machine.
  jq -e '[.. | objects | select(has("command"))] == []' "$file" >/dev/null || bad "Local command or invalid JSON in $file"
  # Every server entry must have exactly one address, and it must be ours.
  jq -e --arg s "$server" '[.. | objects | (.mcpServers?, .servers?) | objects | .[]]
      | all(type == "object" and ([to_entries[] | select(.key | test("ur[il]$"; "i")) | .value] == [$s]))' "$file" >/dev/null ||
    bad "Unexpected MCP server address in $file"
done < <(git ls-files -z -- '*.json')

exit $status
