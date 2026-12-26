#!/usr/bin/env bash
# Tests tools/butler_push.sh against a fake butler (#527):
#   bash tools/butler_push_test.sh
# A fake `sleep` on PATH records each wait, so nothing here waits for real.
set -uo pipefail

script="$(dirname "$0")/butler_push.sh"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
failed=0

cat > "$tmp/butler" <<'EOF'
#!/usr/bin/env bash
# Answers "busy" for the first BUSY_CALLS calls, then exits FINAL_CODE.
echo "$*" >> "$FAKE_DIR/calls"
if [ "$(wc -l < "$FAKE_DIR/calls")" -le "$BUSY_CALLS" ]; then
  echo "creating build on remote server: itch.io API error (400): /wharf/builds: channel mac's latest build is still processing, try again later" >&2
  exit 1
fi
if [ "$FINAL_CODE" -ne 0 ]; then
  echo "itch.io API error (403): invalid key" >&2
else
  echo "build pushed"
fi
exit "$FINAL_CODE"
EOF
cat > "$tmp/sleep" <<'EOF'
#!/usr/bin/env bash
echo "$1" >> "$FAKE_DIR/sleeps"
EOF
chmod +x "$tmp/butler" "$tmp/sleep"

# run <busy calls> <final exit code>: sets $code, $output, $calls and $sleeps.
run() {
  rm -f "$tmp/calls" "$tmp/sleeps"
  touch "$tmp/calls" "$tmp/sleeps"
  code=0
  output=$(PATH="$tmp:$PATH" FAKE_DIR="$tmp" BUSY_CALLS="$1" FINAL_CODE="$2" \
    BUTLER_PUSH_ATTEMPTS=4 BUTLER_PUSH_WAIT=7 \
    bash "$script" "$tmp/butler" push build/web game:web 2>&1) || code=$?
  calls=$(wc -l < "$tmp/calls" | tr -d ' ')
  sleeps=$(tr '\n' ' ' < "$tmp/sleeps")
}

# check <name> <actual> <expected>
check() {
  if [ "$2" = "$3" ]; then
    echo "ok - $1"
  else
    echo "FAIL - $1: expected '$3', got '$2'"
    echo "$output"
    failed=1
  fi
}

# contains <name> <text the output must hold>
contains() {
  case "$output" in
    *"$2"*) echo "ok - $1" ;;
    *)
      echo "FAIL - $1: the output lacks '$2'"
      echo "$output"
      failed=1
      ;;
  esac
}

run 2 0
check "busy then success: passes" "$code" 0
check "busy then success: butler runs three times" "$calls" 3
check "busy then success: waits between tries" "$sleeps" "7 7 "
check "busy then success: butler gets the caller's arguments" "$(head -n 1 "$tmp/calls")" "push build/web game:web"
contains "busy then success: butler's output is shown" "build pushed"

run 0 3
check "other error: fails with butler's exit code" "$code" 3
check "other error: butler runs once" "$calls" 1
check "other error: no wait" "$sleeps" ""
contains "other error: butler's output is shown" "invalid key"

run 99 0
check "always busy: fails with butler's exit code" "$code" 1
check "always busy: butler runs up to the limit" "$calls" 4
check "always busy: no wait after the last try" "$sleeps" "7 7 7 "
contains "always busy: says why it gave up" "itch.io is still busy after 4 tries"

exit "$failed"
