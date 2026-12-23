## The city level as a round paper token whose outer ring fills up with xp.
class_name LevelBadge
extends Control

## Measures in points: whole token, and the radii of its rings.
const DIAMETER: float = 42.0
const OUTER_RADIUS: float = 20.0
const TRACK_RADIUS: float = 18.0
const RING_RADIUS: float = 15.8
const RING_WIDTH: float = 4.4
const INNER_RADIUS: float = 13.6
const FACE_RADIUS: float = 11.8
const ARC_POINTS: int = 40

var _level: int = 1
var _progress: float = 0.0


func _init() -> void:
	custom_minimum_size = UiStyle.size(Vector2.ONE * DIAMETER)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER


## Shows [param level] with [param progress] (0..1) towards the next one.
func show_level(level: int, progress: float) -> void:
	_level = level
	_progress = clampf(progress, 0.0, 1.0)
	queue_redraw()


func _draw() -> void:
	var centre: Vector2 = size / 2.0
	_disc(centre + Vector2.ONE * UiStyle.px(UiStyle.SHADOW), OUTER_RADIUS, UiStyle.INK)
	_disc(centre, OUTER_RADIUS, UiStyle.INK)
	_disc(centre, TRACK_RADIUS, UiStyle.TRACK)
	if _progress > 0.0:
		draw_arc(centre, UiStyle.px(RING_RADIUS), -PI / 2.0, -PI / 2.0 + TAU * _progress, ARC_POINTS, UiStyle.PLAY, UiStyle.px(RING_WIDTH), true)
	_disc(centre, INNER_RADIUS, UiStyle.INK)
	_disc(centre, FACE_RADIUS, UiStyle.PRIMARY)
	var font: Font = UiStyle.font(UiStyle.Cut.NUMBER)
	var font_size: int = UiStyle.pxi(UiStyle.BODY)
	var baseline: float = centre.y + (font.get_ascent(font_size) - font.get_descent(font_size)) / 2.0
	draw_string(font, Vector2(0.0, baseline), str(_level), HORIZONTAL_ALIGNMENT_CENTER, size.x, font_size, UiStyle.INK)


func _disc(centre: Vector2, points: float, colour: Color) -> void:
	draw_circle(centre, UiStyle.px(points), colour, true, -1.0, true)
