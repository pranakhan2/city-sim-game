#!/usr/bin/env bash
# Rendering / frame-time benchmark for the city, main menu and home scenes.
#
# Usage: tools/benchmark_city.sh [WIDTHxHEIGHT]
#
# Runs every scenario twice through tools/benchmark/benchmark_runner.tscn:
#   - headless (dummy renderer): CPU frame time only, draw counts are 0
#   - under xvfb with software GL (llvmpipe): draw calls, objects,
#     primitives and frame time. Software GL numbers are only meaningful
#     relative to each other (a phone GPU is far faster at fill, far slower
#     per draw call than the CPU cost suggests), so compare before/after.
# and prints one markdown table:
#   draw calls  - all draw calls (3D scene + shadow passes + 2D UI)
#   3D draws    - the 3D part only (scene + shadow passes)
#   primitives  - triangles drawn (3D, shadow passes included)
#   place       - ms for one road / one tree placement in that city
#                 (CityMap.place, everything listening to map_changed and
#                 the CityView rebuild); "view" = the CityView part alone.
# Scenarios use DebugPresets saves (written to a scratch save file).
set -uo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT="${GODOT:-godot}"
RESOLUTION="${1:-1280x720}"
RUNNER="res://tools/benchmark/benchmark_runner.tscn"
SCENARIOS=(
	"city:fresh default"
	"city:fresh far"
	"city:small_town default"
	"city:big_city default"
	"city:big_city far"
	"city:end_game far"
	"menu:fresh default"
	"menu:big_city default"
	"home:fresh default"
)

"$GODOT" --headless --path "$PROJECT_DIR" --import >/dev/null 2>&1

results="$(mktemp)"
trap 'rm -f "$results"' EXIT
for entry in "${SCENARIOS[@]}"; do
	read -r scenario camera <<<"$entry"
	headless="$(timeout 120 "$GODOT" --headless --path "$PROJECT_DIR" "$RUNNER" -- "$scenario" "$camera" 2>&1 | grep '^BENCH ' | sed 's/^BENCH //')"
	gl="$(timeout 180 xvfb-run -a -s "-screen 0 ${RESOLUTION}x24" "$GODOT" --path "$PROJECT_DIR" \
		--rendering-driver opengl3 --resolution "$RESOLUTION" "$RUNNER" -- "$scenario" "$camera" 2>&1 \
		| grep '^BENCH ' | sed 's/^BENCH //')"
	echo "${headless:-{\}}|${gl:-{\}}|$scenario $camera" >>"$results"
done

python3 - "$results" <<'PY'
import json, sys
rows = []
for line in open(sys.argv[1]):
    headless, gl, name = line.rstrip("\n").split("|", 2)
    rows.append((name, json.loads(headless or "{}"), json.loads(gl or "{}")))
print("| scenario | draw calls | 3D draws | primitives | objects | nodes | frame ms headless | frame ms xvfb GL | place road / tree ms (view) |")
print("|---|---:|---:|---:|---:|---:|---:|---:|---:|")
for name, h, g in rows:
    place = "-"
    if "place_road_ms" in h:
        place = "%s / %s (%s)" % (h.get("place_road_ms"), h.get("place_building_ms"), h.get("view_redraw_ms"))
    print("| %s | %s | %s | %s | %s | %s | %s | %s | %s |" % (
        name, g.get("draw_calls", "?"), g.get("draws_scene", "?"), g.get("primitives", "?"), g.get("objects", "?"),
        g.get("nodes", h.get("nodes", "?")), h.get("frame_ms", "?"), g.get("frame_ms", "?"), place))
PY
