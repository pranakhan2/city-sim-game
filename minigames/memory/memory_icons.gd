## Procedural card-face icons for the "Library Memory" mini-game.
##
## Ten library-themed pictures (book, lamp, quill, owl, ...) drawn with
## CanvasItem primitives, so the game needs no image assets. Every icon has
## a different silhouette AND colour, so pairs stay easy to tell apart for
## colour-blind players: shape is the primary cue, colour (mostly from the
## Okabe-Ito colour-blind-safe palette) is a second one.
##
## Icons are drawn in a 100 x 100 "design space" centred on (0, 0) and scaled
## to the card, which keeps the coordinates below easy to read and tweak.
## Call [method draw_icon] from a Control's [code]_draw()[/code].
class_name MemoryIcons
extends RefCounted

## Icon ids, in the order the rules pick from (0 .. ICON_COUNT - 1).
enum Icon { BOOK, LAMP, QUILL, OWL, GLOBE, HOURGLASS, KEY, CANDLE, SCROLL, SPECTACLES }

## Number of distinct icons; MemoryRules.icon_pool_size is set from this.
const ICON_COUNT: int = 10

## Width and height of the design space the icons are drawn in.
const DESIGN_SIZE: float = 100.0

## Okabe-Ito palette plus a few earthy extras, named for readability.
const BLUE: Color = Color("0072b2")
const SKY_BLUE: Color = Color("56b4e9")
const BLUISH_GREEN: Color = Color("009e73")
const YELLOW: Color = Color("f0e442")
const ORANGE: Color = Color("e69f00")
const VERMILLION: Color = Color("d55e00")
const REDDISH_PURPLE: Color = Color("cc79a7")
const BRASS: Color = Color("b8860b")
const WOOD_BROWN: Color = Color("8b5a2b")
const CHARCOAL: Color = Color("2b2b33")

## Dark outline around shapes so light colours (yellow) read on the cream card.
const OUTLINE_COLOUR: Color = Color(0.16, 0.13, 0.12)

## Light details (eyes, labels, lenses).
const HIGHLIGHT_COLOUR: Color = Color(1.0, 0.98, 0.92)

## Outline width in design-space units.
const OUTLINE_WIDTH: float = 3.0

## Width of thick strokes (spectacle frames, globe stand) in design units.
const THICK_STROKE: float = 6.0

## Points used to approximate circles and ellipses.
const CURVE_SEGMENTS: int = 32

## Human-readable names, e.g. for debugging or accessibility text.
const ICON_NAMES: PackedStringArray = [
	"Book", "Lamp", "Quill", "Owl", "Globe", "Hourglass", "Key", "Candle", "Scroll", "Spectacles",
]

## Main colour of each icon (index = icon id), used for card-face accents.
const ICON_COLOURS: Array[Color] = [
	BLUE, YELLOW, BLUISH_GREEN, ORANGE, SKY_BLUE, VERMILLION, BRASS, REDDISH_PURPLE, WOOD_BROWN, CHARCOAL,
]


## Draws icon [param icon_id] on [param canvas], centred on [param centre]
## and fitting a square of [param size] pixels. Resets the canvas transform
## afterwards.
static func draw_icon(canvas: CanvasItem, icon_id: int, centre: Vector2, size: float) -> void:
	canvas.draw_set_transform(centre, 0.0, Vector2.ONE * size / DESIGN_SIZE)
	match icon_id:
		Icon.BOOK: _draw_book(canvas)
		Icon.LAMP: _draw_lamp(canvas)
		Icon.QUILL: _draw_quill(canvas)
		Icon.OWL: _draw_owl(canvas)
		Icon.GLOBE: _draw_globe(canvas)
		Icon.HOURGLASS: _draw_hourglass(canvas)
		Icon.KEY: _draw_key(canvas)
		Icon.CANDLE: _draw_candle(canvas)
		Icon.SCROLL: _draw_scroll(canvas)
		Icon.SPECTACLES: _draw_spectacles(canvas)
		_: push_warning("MemoryIcons: unknown icon id %d" % icon_id)
	canvas.draw_set_transform(Vector2.ZERO)


## Main colour of [param icon_id] (white for unknown ids).
static func colour_of(icon_id: int) -> Color:
	return ICON_COLOURS[icon_id] if icon_id >= 0 and icon_id < ICON_COLOURS.size() else Color.WHITE


# --- Icons -------------------------------------------------------------------

static func _draw_book(canvas: CanvasItem) -> void:
	_outlined_rect(canvas, Rect2(-30, -40, 60, 80), BLUE)
	_outlined_rect(canvas, Rect2(-30, -40, 12, 80), BLUE.darkened(0.35))
	_outlined_rect(canvas, Rect2(-8, -24, 30, 16), HIGHLIGHT_COLOUR)
	# Ribbon bookmark hanging out of the bottom.
	_outlined_polygon(canvas, PackedVector2Array([
		Vector2(8, 40), Vector2(16, 40), Vector2(16, 50), Vector2(12, 45), Vector2(8, 50)]), VERMILLION)


static func _draw_lamp(canvas: CanvasItem) -> void:
	# Soft glow under the shade.
	_outlined_polygon(canvas, PackedVector2Array([
		Vector2(-30, -2), Vector2(30, -2), Vector2(42, 30), Vector2(-42, 30)]), YELLOW.lightened(0.6), false)
	_outlined_rect(canvas, Rect2(-4, -4, 8, 38), WOOD_BROWN)
	_outlined_rect(canvas, Rect2(-26, 32, 52, 12), WOOD_BROWN)
	_outlined_polygon(canvas, PackedVector2Array([
		Vector2(-16, -42), Vector2(16, -42), Vector2(34, -4), Vector2(-34, -4)]), YELLOW)


static func _draw_quill(canvas: CanvasItem) -> void:
	var tip: Vector2 = Vector2(30, -44)
	var base: Vector2 = Vector2(-16, 26)
	_outlined_polygon(canvas, _leaf_points(tip, base, 16.0), BLUISH_GREEN)
	canvas.draw_line(tip.lerp(base, 0.1), base, BLUISH_GREEN.darkened(0.5), OUTLINE_WIDTH, true)
	# Ink nib.
	canvas.draw_line(base, Vector2(-30, 46), OUTLINE_COLOUR, THICK_STROKE, true)


static func _draw_owl(canvas: CanvasItem) -> void:
	_outlined_polygon(canvas, PackedVector2Array([
		Vector2(-30, -18), Vector2(-24, -46), Vector2(-8, -28)]), ORANGE.darkened(0.25))
	_outlined_polygon(canvas, PackedVector2Array([
		Vector2(30, -18), Vector2(24, -46), Vector2(8, -28)]), ORANGE.darkened(0.25))
	_outlined_polygon(canvas, _ellipse_points(Vector2(0, 6), Vector2(32, 40)), ORANGE)
	_outlined_polygon(canvas, _ellipse_points(Vector2(0, 22), Vector2(18, 20)), ORANGE.lightened(0.45), false)
	for side: float in [-1.0, 1.0]:
		var eye: Vector2 = Vector2(13 * side, -10)
		_outlined_polygon(canvas, _ellipse_points(eye, Vector2(12, 12)), HIGHLIGHT_COLOUR)
		canvas.draw_circle(eye, 5.0, OUTLINE_COLOUR, true, -1.0, true)
	_outlined_polygon(canvas, PackedVector2Array([Vector2(-5, 2), Vector2(5, 2), Vector2(0, 12)]), WOOD_BROWN)


static func _draw_globe(canvas: CanvasItem) -> void:
	var centre: Vector2 = Vector2(0, -8)
	var radius: float = 32.0
	# Stand: a half ring around the globe, a stem and a foot.
	canvas.draw_arc(centre, radius + 7, deg_to_rad(20), deg_to_rad(200), CURVE_SEGMENTS, WOOD_BROWN, THICK_STROKE, true)
	_outlined_rect(canvas, Rect2(-4, 30, 8, 10), WOOD_BROWN)
	_outlined_rect(canvas, Rect2(-24, 40, 48, 8), WOOD_BROWN)
	_outlined_polygon(canvas, _ellipse_points(centre, Vector2(radius, radius)), SKY_BLUE)
	# Meridian and parallels.
	canvas.draw_polyline(_closed(_ellipse_points(centre, Vector2(radius * 0.45, radius))), OUTLINE_COLOUR, OUTLINE_WIDTH * 0.7, true)
	canvas.draw_line(centre + Vector2(0, -radius), centre + Vector2(0, radius), OUTLINE_COLOUR, OUTLINE_WIDTH * 0.7, true)
	canvas.draw_line(centre + Vector2(-radius, 0), centre + Vector2(radius, 0), OUTLINE_COLOUR, OUTLINE_WIDTH * 0.7, true)
	for latitude: float in [-0.55, 0.55]:
		var half_width: float = radius * sqrt(1.0 - latitude * latitude)
		var y: float = centre.y + radius * latitude
		canvas.draw_line(Vector2(-half_width, y), Vector2(half_width, y), OUTLINE_COLOUR, OUTLINE_WIDTH * 0.7, true)


static func _draw_hourglass(canvas: CanvasItem) -> void:
	_outlined_polygon(canvas, PackedVector2Array([
		Vector2(-24, -38), Vector2(24, -38), Vector2(4, 0), Vector2(24, 38), Vector2(-24, 38), Vector2(-4, 0)]),
		HIGHLIGHT_COLOUR)
	# Sand: what is left on top and the pile at the bottom.
	_outlined_polygon(canvas, PackedVector2Array([Vector2(-14, -20), Vector2(14, -20), Vector2(0, -2)]), VERMILLION, false)
	_outlined_polygon(canvas, PackedVector2Array([Vector2(-22, 37), Vector2(22, 37), Vector2(0, 16)]), VERMILLION, false)
	_outlined_rect(canvas, Rect2(-32, -46, 64, 9), VERMILLION.darkened(0.3))
	_outlined_rect(canvas, Rect2(-32, 37, 64, 9), VERMILLION.darkened(0.3))


static func _draw_key(canvas: CanvasItem) -> void:
	_outlined_rect(canvas, Rect2(-14, -6, 56, 12), BRASS)
	_outlined_rect(canvas, Rect2(24, 6, 7, 14), BRASS)
	_outlined_rect(canvas, Rect2(35, 6, 7, 9), BRASS)
	_outlined_polygon(canvas, _ellipse_points(Vector2(-26, 0), Vector2(20, 20)), BRASS)
	_outlined_polygon(canvas, _ellipse_points(Vector2(-26, 0), Vector2(8, 8)), HIGHLIGHT_COLOUR)


static func _draw_candle(canvas: CanvasItem) -> void:
	_outlined_polygon(canvas, _ellipse_points(Vector2(0, 40), Vector2(30, 8)), WOOD_BROWN)
	_outlined_rect(canvas, Rect2(-13, -12, 26, 50), REDDISH_PURPLE)
	canvas.draw_line(Vector2(0, -12), Vector2(0, -18), OUTLINE_COLOUR, OUTLINE_WIDTH, true)
	_outlined_polygon(canvas, _leaf_points(Vector2(0, -48), Vector2(0, -16), 10.0), YELLOW)
	_outlined_polygon(canvas, _leaf_points(Vector2(0, -34), Vector2(0, -18), 4.0), ORANGE, false)


static func _draw_scroll(canvas: CanvasItem) -> void:
	_outlined_rect(canvas, Rect2(-26, -30, 52, 60), WOOD_BROWN.lightened(0.55))
	for line_y: float in [-16.0, -4.0, 8.0, 20.0]:
		canvas.draw_line(Vector2(-16, line_y), Vector2(16, line_y), WOOD_BROWN, OUTLINE_WIDTH, true)
	_outlined_rect(canvas, Rect2(-34, -40, 68, 12), WOOD_BROWN)
	_outlined_rect(canvas, Rect2(-34, 28, 68, 12), WOOD_BROWN)


static func _draw_spectacles(canvas: CanvasItem) -> void:
	var lens_radius: float = 16.0
	for side: float in [-1.0, 1.0]:
		var lens: Vector2 = Vector2(21 * side, 4)
		canvas.draw_circle(lens, lens_radius, SKY_BLUE.lightened(0.6), true, -1.0, true)
		canvas.draw_circle(lens, lens_radius, CHARCOAL, false, THICK_STROKE, true)
		# Temple arm going back towards the ear.
		canvas.draw_line(lens + Vector2(lens_radius * side, -4), Vector2(48 * side, -14), CHARCOAL, THICK_STROKE, true)
	canvas.draw_arc(Vector2(0, 2), 7.0, PI, TAU, CURVE_SEGMENTS / 2, CHARCOAL, THICK_STROKE, true)


# --- Drawing helpers ---------------------------------------------------------

## Fills [param rect] with [param colour] and outlines it.
static func _outlined_rect(canvas: CanvasItem, rect: Rect2, colour: Color) -> void:
	canvas.draw_rect(rect, colour, true)
	canvas.draw_rect(rect, OUTLINE_COLOUR, false, OUTLINE_WIDTH)


## Fills a polygon and (optionally) draws a closed outline around it.
static func _outlined_polygon(canvas: CanvasItem, points: PackedVector2Array, colour: Color, outlined: bool = true) -> void:
	canvas.draw_colored_polygon(points, colour)
	if outlined:
		canvas.draw_polyline(_closed(points), OUTLINE_COLOUR, OUTLINE_WIDTH, true)


## [param points] with the first point repeated at the end (closed outline).
static func _closed(points: PackedVector2Array) -> PackedVector2Array:
	var closed: PackedVector2Array = points.duplicate()
	closed.append(points[0])
	return closed


## Points around an ellipse at [param centre] with [param radii].
static func _ellipse_points(centre: Vector2, radii: Vector2) -> PackedVector2Array:
	var points: PackedVector2Array = []
	for i: int in CURVE_SEGMENTS:
		var angle: float = TAU * i / CURVE_SEGMENTS
		points.append(centre + Vector2(cos(angle) * radii.x, sin(angle) * radii.y))
	return points


## A pointed leaf/flame shape from [param tip] to [param base], at most
## [param half_width] wide either side of the axis.
static func _leaf_points(tip: Vector2, base: Vector2, half_width: float) -> PackedVector2Array:
	var axis: Vector2 = base - tip
	var normal: Vector2 = axis.orthogonal().normalized()
	var left: PackedVector2Array = []
	var right: PackedVector2Array = []
	var steps: int = CURVE_SEGMENTS / 2
	for i: int in range(steps + 1):
		var t: float = float(i) / steps
		# sin() gives a fat middle and pointed ends; sqrt keeps the base rounder.
		var width: float = sin(PI * sqrt(t) * 0.92) * half_width
		var on_axis: Vector2 = tip + axis * t
		left.append(on_axis + normal * width)
		right.append(on_axis - normal * width)
	right.reverse()
	return left + right
