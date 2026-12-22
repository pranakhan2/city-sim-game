#!/usr/bin/env bash
# Long headless traffic simulations (every test map, several seeds): prints
# what the cars did, the largest turn rate / sideslip / speed change seen and
# anything that would look wrong. Exits non-zero if there was any problem.
# The quick version of the same checks is tests/test_traffic.gd.
#
# Usage: tools/traffic_sweep.sh [steps-per-run] [seeds] [map]
#   maps: tiny small_town small_grid big_city to_the_edge
set -uo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT="${GODOT:-godot}"

"$GODOT" --headless --path "$PROJECT_DIR" --import >/dev/null 2>&1
"$GODOT" --headless --path "$PROJECT_DIR" res://tools/traffic/traffic_sweep.tscn -- "$@" 2>&1 | grep -v -i "alsa"
exit "${PIPESTATUS[0]}"
