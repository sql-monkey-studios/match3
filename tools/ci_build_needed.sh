#!/usr/bin/env bash
# Can a push change a build? (.github/workflows/deploy-web.yml)
#   bash tools/ci_build_needed.sh <commit before> <commit after>
# Prints build=false for a push of docs only: .md files, docs/, changelog.d/ and
# test-results/ (none is exported or read by the game), with or without the version
# stamp every PR makes in scripts/RunData.gd. Anything else, and any doubt, is build=true.
set -uo pipefail

build=true
if files=$(git diff --name-only --no-renames "$1" "$2" 2>/dev/null); then
  other=$(printf '%s\n' "$files" | grep -vE '\.md$|^docs/|^changelog\.d/|^test-results/' || true)
  if [ -z "$other" ]; then
    build=false
  elif [ "$other" = scripts/RunData.gd ] && [ "$files" != "$other" ]; then
    changed=$(git diff -U0 "$1" "$2" -- "$other" | grep -E '^[-+]' | grep -vE '^(\+\+\+|---) ')
    # a here-string, not a pipe: with pipefail, grep -q leaving early would fail the writer on a large diff
    grep -qvE '^[-+]const VERSION: String = "[0-9.]+"$' <<<"$changed" || build=false
  fi
fi
echo "build=$build"
