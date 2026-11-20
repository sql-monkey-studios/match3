#!/bin/bash
# Usage: pf-bump-version.sh <pr-number>   Sets RunData.VERSION to "0.<pr-number>" (the build maps 1:1 to the PR).
# Run at SHIP time by the merger (hive-ship.sh runs it as hive.conf POST_PR_CMD), not when the PR is created, so open PRs never conflict on this line.
pr=${1:?usage: pf-bump-version.sh <pr-number>}
case $pr in ''|*[!0-9]*) echo "bad PR number: $pr" >&2; exit 2;; esac
f=scripts/RunData.gd
cur=$(grep -o 'const VERSION: String = "[0-9.]*"' "$f" | grep -o '"[0-9.]*"' | tr -d '"')
[ "$cur" = "0.$pr" ] && { echo "VERSION already 0.$pr"; exit 0; }
sed -i.bak "s/const VERSION: String = \"[0-9.]*\"/const VERSION: String = \"0.$pr\"/" "$f" && rm -f "$f.bak"
grep -q "const VERSION: String = \"0.$pr\"" "$f" && echo "VERSION $cur -> 0.$pr" || { echo "bump failed" >&2; exit 1; }
