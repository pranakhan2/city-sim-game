## Backdrop for the "Market Sort" mini-game: a market stall.
##
## A striped awning with a scalloped edge across the top and wooden boards
## below, drawn procedurally and kept muted so the belt and crates in front
## stay the focus. [member urgency] (0..1) warms the boards towards red in
## the last seconds of the round.
class_name SortingBackground
extends Control

## Height of the awning, as a fraction of the screen height (within limits).
const AWNING_RATIO: float = 0.14
const MIN_AWNING_HEIGHT: float = 70.0
const MAX_AWNING_HEIGHT: float = 140.0

## Width of each awning stripe.
const STRIPE_WIDTH: float = 64.0

## Radius of the scallops along the awning's bottom edge (half a stripe).
const SCALLOP_RADIUS: float = STRIPE_WIDTH / 2.0

## Height of one wooden board on the back wall.
const BOARD_HEIGHT: float = 56.0

## Width of the seam line between boards.
const SEAM_WIDTH: float = 2.0

const STRIPE_LIGHT: Color = Color(0.93, 0.88, 0.76)
const STRIPE_DARK: Color = Color(0.2, 0.5, 0.52)
const WALL_COLOUR: Color = Color(0.36, 0.25, 0.17)
const SEAM_COLOUR: Color = Color(0.27, 0.18, 0.12)

## Colour the wall is pulled towards at full urgency.
const URGENT_COLOUR: Color = Color(0.55, 0.16, 0.12)

## Most the wall is tinted at full urgency.
const MAX_URGENT_TINT: float = 0.45

## 0 = calm, 1 = round about to end.
var urgency: float = 0.0:
	set(value):
		urgency = clampf(value, 0.0, 1.0)
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	var wall: Color = WALL_COLOUR.lerp(URGENT_COLOUR, urgency * MAX_URGENT_TINT)
	draw_rect(Rect2(Vector2.ZERO, size), wall)
	var y: float = 0.0
	while y < size.y:
		draw_line(Vector2(0, y), Vector2(size.x, y), SEAM_COLOUR, SEAM_WIDTH)
		y += BOARD_HEIGHT
	_draw_awning(clampf(size.y * AWNING_RATIO, MIN_AWNING_HEIGHT, MAX_AWNING_HEIGHT))


func _draw_awning(height: float) -> void:
	var stripe: int = 0
	var x: float = 0.0
	while x < size.x:
		var colour: Color = STRIPE_DARK if stripe % 2 == 0 else STRIPE_LIGHT
		draw_rect(Rect2(x, 0, STRIPE_WIDTH, height), colour)
		draw_circle(Vector2(x + SCALLOP_RADIUS, height), SCALLOP_RADIUS, colour, true, -1.0, true)
		x += STRIPE_WIDTH
		stripe += 1
