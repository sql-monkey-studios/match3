#!/usr/bin/env bash
# Runs a butler push, trying again while itch.io is still processing the
# channel's previous build (#527):
#   bash tools/butler_push.sh <butler command...>
# Any other failure exits at once with butler's exit code.
# BUTLER_PUSH_ATTEMPTS and BUTLER_PUSH_WAIT (seconds) override the limits.
set -uo pipefail

attempts="${BUTLER_PUSH_ATTEMPTS:-10}"
wait_seconds="${BUTLER_PUSH_WAIT:-60}"
log=$(mktemp)
trap 'rm -f "$log"' EXIT

try=1
while true; do
  "$@" 2>&1 | tee "$log"
  code=${PIPESTATUS[0]}
  if [ "$code" -eq 0 ] || ! grep -qF "latest build is still processing" "$log"; then
    exit "$code"
  fi
  if [ "$try" -ge "$attempts" ]; then
    echo "butler push failed: itch.io is still busy after $attempts tries"
    exit "$code"
  fi
  echo "itch.io is still processing the previous build; try $try of $attempts, waiting ${wait_seconds}s"
  sleep "$wait_seconds"
  try=$((try + 1))
done
