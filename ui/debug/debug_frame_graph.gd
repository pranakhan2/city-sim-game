## A small line graph of recent frame times (debug performance readout).
##
## Draws the samples in [DebugFrameStats] left (oldest) to right, with
## guide lines at 60 fps and 30 fps so spikes are easy to judge.
class_name DebugFrameGraph
extends Control

## Size of the graph (points).
const GRAPH_SIZE: Vector2 = Vector2(170.0, 40.0)

## Frame time at the top edge; grows to fit the slowest frame shown, so
## slow software-rendered or phone frames still draw a readable line.
const MIN_TOP_MS: float = 50.0
## Headroom above the slowest frame.
const TOP_HEADROOM: float = 1.15

## Guide lines (frame times of 60 and 30 fps) and their colours.
const GUIDE_60_MS: float = 1000.0 / 60.0
const GUIDE_30_MS: float = 1000.0 / 30.0
const GUIDE_60_COLOUR: Color = Color(UiStyle.POSITIVE, 0.6)
const GUIDE_30_COLOUR: Color = Color(UiStyle.PRIMARY, 0.6)

## Background and line colours.
const BACKGROUND_COLOUR: Color = Color(UiStyle.INK, 0.5)
const LINE_COLOUR: Color = UiStyle.SURFACE
const LINE_WIDTH: float = 1.5

## Samples come from here (set by the readout).
var stats: DebugFrameStats

var _top_ms: float = MIN_TOP_MS


func _init() -> void:
	custom_minimum_size = UiStyle.size(GRAPH_SIZE)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BACKGROUND_COLOUR)
	_top_ms = MIN_TOP_MS if stats == null else maxf(MIN_TOP_MS, stats.get_worst_ms() * TOP_HEADROOM)
	_draw_guide(GUIDE_60_MS, GUIDE_60_COLOUR)
	_draw_guide(GUIDE_30_MS, GUIDE_30_COLOUR)
	if stats == null:
		return
	var samples: PackedFloat32Array = stats.get_samples()
	if samples.size() < 2:
		return
	var points: PackedVector2Array = []
	points.resize(samples.size())
	var step: float = size.x / float(samples.size() - 1)
	for index: int in samples.size():
		points[index] = Vector2(index * step, _y_for(samples[index]))
	draw_polyline(points, LINE_COLOUR, LINE_WIDTH)


func _draw_guide(frame_ms: float, colour: Color) -> void:
	var y: float = _y_for(frame_ms)
	draw_line(Vector2(0, y), Vector2(size.x, y), colour)


func _y_for(frame_ms: float) -> float:
	return size.y * (1.0 - clampf(frame_ms / _top_ms, 0.0, 1.0))
