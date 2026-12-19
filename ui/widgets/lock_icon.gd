## A small padlock drawn with shapes (no image or emoji font needed), shown
## on catalogue items that unlock at a higher city level.
class_name LockIcon
extends Control

## Size of the whole icon.
const ICON_SIZE: Vector2 = Vector2(22, 26)

## Body takes the lower part of the icon; the shackle arcs above it.
const BODY_HEIGHT_RATIO: float = 0.6
const SHACKLE_WIDTH: float = 3.0
const SHACKLE_RADIUS_RATIO: float = 0.3
const BODY_CORNER_RADIUS: int = 3

## Colour of the padlock.
@export var colour: Color = Color(0.4, 0.4, 0.45)


func _init() -> void:
	custom_minimum_size = ICON_SIZE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var body_height: float = size.y * BODY_HEIGHT_RATIO
	var body: Rect2 = Rect2(0.0, size.y - body_height, size.x, body_height)
	var shackle_radius: float = size.x * SHACKLE_RADIUS_RATIO
	var shackle_centre: Vector2 = Vector2(size.x / 2.0, body.position.y)
	draw_arc(shackle_centre, shackle_radius, PI, TAU, 12, colour, SHACKLE_WIDTH, true)
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = colour
	style.set_corner_radius_all(BODY_CORNER_RADIUS)
	draw_style_box(style, body)
