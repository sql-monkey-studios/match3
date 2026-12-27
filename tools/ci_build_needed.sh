#!/usr/bin/env bash
# Can a push change a build? (.github/workflows/deploy-web.yml)
#   bash tools/ci_build_needed.sh <commit before> <commit after>
# Prints build=false for a push of docs only: .md files, docs/, changelog.d/ and
# test-results/ (none is exported or read by the game). Anything else, and any
# doubt, is build=true.
set -uo pipefail

build=true
if files=$(git diff --name-only --no-renames "$1" "$2" 2>/dev/null); then
  other=$(printf '%s\n' "$files" | grep -vE '\.md$|^docs/|^changelog\.d/|^test-results/' || true)
  [ -z "$other" ] && build=false
fi
echo "build=$build"
