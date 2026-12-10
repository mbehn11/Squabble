#!/bin/bash
# Starts a host, then a guest that finds and joins the room, then a late guest that should be refused.
# All three run headless. Passes only if all three pass.
# Generated with Claude Code (Claude Haiku 5.5)
GODOT="/Applications/Godot.app/Contents/MacOS/Godot"
PROJECT="$(cd "$(dirname "$0")/.." && pwd)"
HOST_LOG="$(mktemp)"; GUEST_LOG="$(mktemp)"; LATE_LOG="$(mktemp)"
"$GODOT" --headless --path "$PROJECT" --script res://tests/net_smoke.gd -- host --offline > "$HOST_LOG" 2>&1 &
HOST_PID=$!
for _ in $(seq 1 60); do grep -q ROOM_OPEN "$HOST_LOG" && break; sleep 0.25; done
# Only one window can listen for rooms at a time, so the guests look one after the other.
"$GODOT" --headless --path "$PROJECT" --script res://tests/net_smoke.gd -- guest --offline > "$GUEST_LOG" 2>&1 &
GUEST_PID=$!
for _ in $(seq 1 60); do grep -q "^JOINED\|^FAIL" "$GUEST_LOG" && break; sleep 0.25; done
"$GODOT" --headless --path "$PROJECT" --script res://tests/net_smoke.gd -- late --offline > "$LATE_LOG" 2>&1
LATE_RESULT=$?
wait $GUEST_PID; GUEST_RESULT=$?
wait $HOST_PID; HOST_RESULT=$?
grep -h -E "^PASS|^FAIL|SCRIPT ERROR" "$HOST_LOG" "$GUEST_LOG" "$LATE_LOG"
if [ $HOST_RESULT -eq 0 ] && [ $GUEST_RESULT -eq 0 ] && [ $LATE_RESULT -eq 0 ]; then echo "NET SMOKE: OK"; exit 0; fi
echo "NET SMOKE: FAILED"; exit 1
