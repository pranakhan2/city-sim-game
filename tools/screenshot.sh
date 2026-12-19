#!/usr/bin/env bash
# Renders a scene in a virtual display and saves a PNG.
#
# Usage: tools/screenshot.sh <res://scene.tscn> <out.png> [WIDTHxHEIGHT] [frames]
#   e.g. tools/screenshot.sh res://city/city.tscn screenshots/city.png
#        tools/screenshot.sh res://ui/main_menu/main_menu.tscn menu_phone.png 720x1280
# Uses xvfb + software OpenGL, so it works on headless servers.
set -euo pipefail

if [[ $# -lt 2 ]]; then
	echo "usage: $0 <res://scene.tscn> <out.png> [WIDTHxHEIGHT] [frames]" >&2
	exit 2
fi

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT="${GODOT:-godot}"
SCENE="$1"
OUT="$(realpath -m "$2")"
RESOLUTION="${3:-1280x720}"
FRAMES="${4:-45}"
OUT_DIR="$(dirname "$OUT")"
mkdir -p "$OUT_DIR"
# Keep Godot from importing screenshots saved inside the project as assets.
if [[ "$OUT_DIR" == "$PROJECT_DIR"/* && ! -f "$OUT_DIR/.gdignore" ]]; then
	touch "$OUT_DIR/.gdignore"
fi

timeout 120 xvfb-run -a -s "-screen 0 ${RESOLUTION}x24" \
	"$GODOT" --path "$PROJECT_DIR" --rendering-driver opengl3 --resolution "$RESOLUTION" \
	res://tools/screenshot/screenshot_runner.tscn -- "$SCENE" "$OUT" "$FRAMES" 2>&1 \
	| grep -v -i "alsa" || true

if [[ ! -f "$OUT" ]]; then
	echo "screenshot.sh: no image was written" >&2
	exit 1
fi
