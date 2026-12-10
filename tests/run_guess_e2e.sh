#!/bin/bash
# Opens a host window and a guest window, plays a full game, and checks both windows agree.
# Generated with Claude Code (Claude Haiku 5.5)
GODOT="/Applications/Godot.app/Contents/MacOS/Godot"
PROJECT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="${1:-$(mktemp -d)}"
mkdir -p "$OUT"
"$GODOT" --path "$PROJECT" --position 80,80 --script res://tests/guess_e2e.gd -- host "$OUT" --profile=test_host --offline > "$OUT/host.log" 2>&1 &
HOST_PID=$!
"$GODOT" --path "$PROJECT" --position 520,80 --script res://tests/guess_e2e.gd -- guest "$OUT" --profile=test_guest --offline > "$OUT/guest.log" 2>&1 &
GUEST_PID=$!
wait $HOST_PID; HOST_RESULT=$?
wait $GUEST_PID; GUEST_RESULT=$?
grep -h -E "^HISTORY|^SECRET|^GAMES_RECORDED|^PASS|^FAIL|SCRIPT ERROR" "$OUT/host.log" "$OUT/guest.log"
HOST_HISTORY=$(grep -h "^HISTORY host" "$OUT/host.log" | sed 's/^HISTORY host //')
GUEST_HISTORY=$(grep -h "^HISTORY guest" "$OUT/guest.log" | sed 's/^HISTORY guest //')
HOST_SECRET=$(grep -h "^SECRET host" "$OUT/host.log" | sed 's/^SECRET host //')
GUEST_SECRET=$(grep -h "^SECRET guest" "$OUT/guest.log" | sed 's/^SECRET guest //')
if [ $HOST_RESULT -eq 0 ] && [ $GUEST_RESULT -eq 0 ] && [ -n "$HOST_HISTORY" ] && [ "$HOST_HISTORY" = "$GUEST_HISTORY" ] && [ "$HOST_SECRET" = "$GUEST_SECRET" ]; then
  echo "GUESS E2E: OK"; exit 0; fi
echo "GUESS E2E: FAILED"; exit 1
