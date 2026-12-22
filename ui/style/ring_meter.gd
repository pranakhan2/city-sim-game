## A round progress ring with a soft track, used by the toybox look for
## needs and the city level.
class_name RingMeter
extends Control

const WIDTH: float = 6.0

var _progress: float = 0.0
var _text: String = ""


func _init(points: float) -> void:
	custom_minimum_size = Vector2.ONE * points
	size_flags_vertical = Control.SIZE_SHRINK_CENTER


## Shows [param progress] (0..1) around [param text].
func set_progress(progress: float, text: String) -> void:
	_progress = progress
	_text = text
	queue_redraw()


func _draw() -> void:
	var centre: Vector2 = size / 2.0
	var radius: float = size.x / 2.0
	draw_circle(centre + Vector2(0, 2), radius, Color("#cbbdea"), true, -1.0, true)
	draw_circle(centre, radius, UiStyle.colour("surface"), true, -1.0, true)
	draw_ring(self, centre, radius - 5.0, _progress, UiStyle.colour("accent"))
	var font: Font = UiStyle.font("number")
	draw_string_outline(font, centre + Vector2(-radius, 7), _text, HORIZONTAL_ALIGNMENT_CENTER, radius * 2.0, 19, 1, UiStyle.colour("ink"))
	draw_string(font, centre + Vector2(-radius, 7), _text, HORIZONTAL_ALIGNMENT_CENTER, radius * 2.0, 19, UiStyle.colour("ink"))


## Draws the ring itself on any canvas item.
static func draw_ring(canvas: CanvasItem, centre: Vector2, radius: float, progress: float, colour: Color) -> void:
	canvas.draw_arc(centre, radius, 0, TAU, 48, UiStyle.colour("track"), WIDTH, true)
	if progress <= 0.0:
		return
	var from: float = -PI / 2.0
	var to: float = from + TAU * clampf(progress, 0.0, 1.0)
	canvas.draw_arc(centre, radius, from, to, 48, colour, WIDTH, true)
	for angle: float in [from, to]:
		canvas.draw_circle(centre + Vector2.from_angle(angle) * radius, WIDTH / 2.0, colour, true, -1.0, true)
