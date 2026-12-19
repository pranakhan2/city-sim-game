#!/usr/bin/env bash
# Runs the headless smoke tests in tests/test_*.gd.
#
# Usage: tools/run_tests.sh [name-filter]
# Exit code is non-zero if any test fails OR the engine reports a script
# error (a runtime error inside a test would otherwise only be printed).
set -uo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT="${GODOT:-godot}"
# Safety net so a hung test can never block CI forever.
TIMEOUT_SECONDS="${TEST_TIMEOUT_SECONDS:-300}"

# Import first so newly added class_name scripts (e.g. a new test) are registered.
"$GODOT" --headless --path "$PROJECT_DIR" --import >/dev/null 2>&1

output="$(timeout "$TIMEOUT_SECONDS" "$GODOT" --headless --path "$PROJECT_DIR" res://tests/framework/test_runner.tscn -- "$@" 2>&1)"
status=$?

# Hide harmless audio-driver noise from headless containers.
echo "$output" | grep -v -i "alsa"

if echo "$output" | grep -q -E "SCRIPT ERROR|Parse Error"; then
	echo "run_tests: script errors were reported (see above)." >&2
	exit 1
fi
exit $status
