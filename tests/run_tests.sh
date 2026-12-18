#!/usr/bin/env bash
# Runs every test: the room play-through, the cover art test against the
# mock SteamGridDB server, and the Synvy test against the mock Synvy server. Usage (from the project folder):
#   GODOT=/path/to/godot tests/run_tests.sh
set -euo pipefail

GODOT="${GODOT:-godot}"
PORT="${MOCK_PORT:-8765}"
SYNVY_PORT="${MOCK_SYNVY_PORT:-8766}"
cd "$(dirname "$0")/.."

"$GODOT" --headless --path . --import >/dev/null 2>&1 || true

echo "== smoke test (room play-through, library, scanner)"
"$GODOT" --headless --path . --script res://tests/smoke_test.gd 2>&1 | tee /tmp/grl_smoke.log
# A script error inside a check stops that check early without failing it, so
# any script error at all fails the run.
if grep -q "SCRIPT ERROR" /tmp/grl_smoke.log; then echo "Script errors in the smoke test"; exit 1; fi
if ! grep -q "SMOKE TEST PASSED" /tmp/grl_smoke.log; then exit 1; fi

echo "== cover art test (real HTTP against tests/mock_sgdb.py)"
python3 tests/mock_sgdb.py "$PORT" >/dev/null 2>&1 &
MOCK_PID=$!
python3 tests/mock_synvy.py "$SYNVY_PORT" >/dev/null 2>&1 &
SYNVY_PID=$!
trap 'kill $MOCK_PID $SYNVY_PID 2>/dev/null || true' EXIT
sleep 1
MOCK_SGDB="http://127.0.0.1:$PORT/api/v2" "$GODOT" --headless --path . --script res://tests/cover_art_test.gd

echo "== Synvy test (real HTTP against tests/mock_synvy.py)"
MOCK_SYNVY="http://127.0.0.1:$SYNVY_PORT" "$GODOT" --headless --path . --script res://tests/synvy_test.gd

echo "== all tests passed"
