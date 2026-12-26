#!/usr/bin/env bash
# Runs one godot check for CI (.github/workflows/ci.yml):
#   bash tools/ci_check.sh <regex a line of the output must match, or ""> <command...>
# Prints the command's output, then fails when the command exits non-zero, when
# the output holds a script error (`godot --quit` exits 0 even then, and so can
# a -s script that does not load), or when the required line is missing.
# ALLOWED_EXIT=<code> also accepts that one exit code, for a command that is
# expected to end with it; the output checks still apply.
set -uo pipefail

want="$1"
shift
log=$(mktemp)
trap 'rm -f "$log"' EXIT
code=0
"$@" > "$log" 2>&1 || code=$?
cat "$log"

if [ "$code" -eq 124 ]; then
  echo "ci check failed: did not finish within the time limit"
  exit "$code"
fi
if [ "$code" -ne 0 ] && [ "$code" != "${ALLOWED_EXIT:-0}" ]; then
  echo "ci check failed: the command exited $code"
  exit "$code"
fi
if grep -qE "SCRIPT ERROR|Failed to load script|Parse Error" "$log"; then
  echo "ci check failed: script errors in the output"
  exit 1
fi
if [ -n "$want" ] && ! grep -qE "$want" "$log"; then
  echo "ci check failed: no line of the output matches: $want"
  exit 1
fi
