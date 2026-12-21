## Draws a small speaker glyph (sound on: two sound waves; off: a cross) on
## any CanvasItem. Shared by the speaker button and the "Tap to enable
## sound" chip, so neither needs an image or an emoji font.
class_name SpeakerIcon
extends RefCounted

## Shape proportions, as fractions of the icon size.
const BODY_WIDTH: float = 0.18
const BODY_HEIGHT: float = 0.3
const CONE_WIDTH: float = 0.2
const CONE_HEIGHT: float = 0.62
const WAVE_RADII: Array[float] = [0.18, 0.32]
const WAVE_HALF_ANGLE: float = 0.85
const CROSS_SIZE: float = 0.16
const LINE_WIDTH_SHARE: float = 0.07
const ARC_POINTS: int = 12


## Draws the glyph [param icon_size] across, centred at [param centre].
static func draw(canvas: CanvasItem, centre: Vector2, icon_size: float, colour: Color, sound_on: bool) -> void:
	var left: float = centre.x - icon_size * 0.36
	var body: Rect2 = Rect2(Vector2(left, centre.y - icon_size * BODY_HEIGHT * 0.5),
		Vector2(icon_size * BODY_WIDTH, icon_size * BODY_HEIGHT))
	canvas.draw_rect(body, colour)
	var cone_left: float = body.end.x - 1.0
	var cone: PackedVector2Array = [
		Vector2(cone_left, body.position.y),
		Vector2(cone_left + icon_size * CONE_WIDTH, centre.y - icon_size * CONE_HEIGHT * 0.5),
		Vector2(cone_left + icon_size * CONE_WIDTH, centre.y + icon_size * CONE_HEIGHT * 0.5),
		Vector2(cone_left, body.end.y),
	]
	canvas.draw_colored_polygon(cone, colour)
	var line_width: float = maxf(2.0, icon_size * LINE_WIDTH_SHARE)
	var mouth: Vector2 = Vector2(cone_left + icon_size * CONE_WIDTH, centre.y)
	if sound_on:
		for radius: float in WAVE_RADII:
			canvas.draw_arc(mouth, icon_size * radius, -WAVE_HALF_ANGLE, WAVE_HALF_ANGLE, ARC_POINTS, colour, line_width, true)
	else:
		var cross_centre: Vector2 = mouth + Vector2(icon_size * 0.24, 0.0)
		var half: float = icon_size * CROSS_SIZE
		canvas.draw_line(cross_centre + Vector2(-half, -half), cross_centre + Vector2(half, half), colour, line_width, true)
		canvas.draw_line(cross_centre + Vector2(-half, half), cross_centre + Vector2(half, -half), colour, line_width, true)
