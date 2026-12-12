#!/usr/bin/env bash
# Runs the headless test suite and fails if Godot prints any script or parse error.
set -u
GODOT="${GODOT:-/c/Users/Admin/Downloads/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe}"
cd "$(dirname "$0")/../.." || exit 1
LOG="$(mktemp)"
"$GODOT" --headless --path . res://scenes/tests/test_runner.tscn -- --only=all 2>&1 | tee "$LOG"
CODE=${PIPESTATUS[0]}
if grep -qE "SCRIPT ERROR|Parse Error|Failed to load script" "$LOG"; then
  echo "FAILED: script errors in the log"
  CODE=1
fi
rm -f "$LOG"
exit "$CODE"
