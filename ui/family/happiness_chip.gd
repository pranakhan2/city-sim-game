## The family happiness indicator on the HUD: a small drawn heart plus
## "86%". The heart is pink while the family is happy and fades towards
## grey as happiness drops. Pressing it opens the family panel.
##
## Display only: [FamilyController] creates it, puts it on the HUD with
## [method Hud.add_status_control] and calls [method set_happiness].
## The heart is drawn procedurally (the UI font has no heart glyph).
class_name HappinessChip
extends Button

## Size of the whole chip (tall enough to be a comfortable touch target).
const CHIP_SIZE: Vector2 = Vector2(150, 48)

## Heart size, and its gap from the chip's left edge.
const HEART_SIZE: float = 34.0
const HEART_LEFT_MARGIN: float = 6.0

## Heart colours at full and zero happiness.
const HAPPY_COLOUR: Color = Color(0.93, 0.33, 0.45)
const SAD_COLOUR: Color = Color(0.6, 0.62, 0.68)

## Matches the HUD's dark text (the chip sits on the light resource panel).
const TEXT_COLOUR: Color = Color(0.17, 0.18, 0.23)

## Heart shape (two round lobes over a triangle), as fractions of HEART_SIZE.
const HEART_LOBE_RADIUS: float = 0.27
const HEART_LOBE_OFFSET: Vector2 = Vector2(0.24, 0.3)
const HEART_TIP_Y: float = 0.92
const HEART_SIDE_Y: float = 0.4

const TEXT_FORMAT: String = "%d%%"
const TOOLTIP: String = "Family happiness - tap for the family"

var _happiness: float = 100.0


func _init() -> void:
	flat = true
	custom_minimum_size = CHIP_SIZE
	alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tooltip_text = TOOLTIP
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		add_theme_color_override(state, TEXT_COLOUR)
	set_happiness(_happiness)


## Shows [param happiness] (0..100).
func set_happiness(happiness: float) -> void:
	_happiness = clampf(happiness, 0.0, 100.0)
	text = TEXT_FORMAT % roundi(_happiness)
	queue_redraw()


func _draw() -> void:
	var colour: Color = SAD_COLOUR.lerp(HAPPY_COLOUR, _happiness / 100.0)
	if disabled:
		colour.a = 0.5
	var origin: Vector2 = Vector2(HEART_LEFT_MARGIN, (size.y - HEART_SIZE) / 2.0)
	var centre_x: float = HEART_SIZE / 2.0
	var radius: float = HEART_SIZE * HEART_LOBE_RADIUS
	for side: float in [-1.0, 1.0]:
		var lobe: Vector2 = Vector2(centre_x + side * HEART_SIZE * HEART_LOBE_OFFSET.x, HEART_SIZE * HEART_LOBE_OFFSET.y)
		draw_circle(origin + lobe, radius, colour)
	var left: float = centre_x - HEART_SIZE * HEART_LOBE_OFFSET.x - radius
	var right: float = centre_x + HEART_SIZE * HEART_LOBE_OFFSET.x + radius
	var points: PackedVector2Array = [
		origin + Vector2(left, HEART_SIZE * HEART_SIDE_Y),
		origin + Vector2(right, HEART_SIZE * HEART_SIDE_Y),
		origin + Vector2(centre_x, HEART_SIZE * HEART_TIP_Y),
	]
	draw_colored_polygon(points, colour)
