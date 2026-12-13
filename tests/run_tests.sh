#!/usr/bin/env bash
# Runs every test: the room play-through and the cover art test against the
# mock SteamGridDB server. Usage (from the project folder):
#   GODOT=/path/to/godot tests/run_tests.sh
set -euo pipefail

GODOT="${GODOT:-godot}"
PORT="${MOCK_PORT:-8765}"
cd "$(dirname "$0")/.."

"$GODOT" --headless --path . --import >/dev/null 2>&1 || true

echo "== smoke test (room play-through, library, scanner)"
"$GODOT" --headless --path . --script res://tests/smoke_test.gd

echo "== cover art test (real HTTP against tests/mock_sgdb.py)"
python3 tests/mock_sgdb.py "$PORT" >/dev/null 2>&1 &
MOCK_PID=$!
trap 'kill $MOCK_PID 2>/dev/null || true' EXIT
sleep 1
MOCK_SGDB="http://127.0.0.1:$PORT/api/v2" "$GODOT" --headless --path . --script res://tests/cover_art_test.gd

echo "== all tests passed"
