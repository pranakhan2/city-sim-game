## Procedural produce pictures for the "Market Sort" mini-game.
##
## Five market goods (apple, bread, cheese, fish, flower) drawn with
## CanvasItem primitives, so the game needs no image assets. Each one has a
## different silhouette AND colour (from the Okabe-Ito colour-blind-safe
## palette), so shape alone is enough to tell them apart. Spoiled items keep
## their silhouette but turn a murky olive and grow stink lines and spots, a
## second cue that does not rely on colour.
##
## Pictures are drawn in a 100 x 100 "design space" centred on (0, 0) and
## scaled to the requested size. Call the draw functions from a Control's
## [code]_draw()[/code].
class_name SortingIcons
extends RefCounted

## Width and height of the design space the pictures are drawn in.
const DESIGN_SIZE: float = 100.0

## Okabe-Ito palette entries, named for readability.
const VERMILLION: Color = Color("d55e00")
const ORANGE: Color = Color("e69f00")
const YELLOW: Color = Color("f0e442")
const BLUE: Color = Color("0072b2")
const SKY_BLUE: Color = Color("56b4e9")
const REDDISH_PURPLE: Color = Color("cc79a7")
const BLUISH_GREEN: Color = Color("009e73")

## Bread crust brown (darker than ORANGE so the loaf reads as baked).
const CRUST_BROWN: Color = Color("b8741a")

## Dark outline around every shape so light colours read on any background.
const OUTLINE_COLOUR: Color = Color(0.16, 0.13, 0.12)

## Light details (eyes, shine).
const HIGHLIGHT_COLOUR: Color = Color(1.0, 0.98, 0.92)

## Spoiled look: every colour is pulled towards this murky olive...
const SPOILED_TINT: Color = Color(0.42, 0.45, 0.25)

## ...by this much (0 = unchanged, 1 = all olive).
const SPOILED_TINT_STRENGTH: float = 0.7

## Mould spots and stink lines on spoiled items.
const MOULD_COLOUR: Color = Color(0.25, 0.2, 0.12)
const STINK_COLOUR: Color = Color(0.55, 0.75, 0.3)

## Outline width and thick strokes, in design-space units.
const OUTLINE_WIDTH: float = 3.0
const THICK_STROKE: float = 6.0

## Points used to approximate circles and ellipses.
const CURVE_SEGMENTS: int = 32

## Human-readable names by [enum SortingRules.Produce] (crate labels, hints).
const PRODUCE_NAMES: PackedStringArray = ["Apples", "Bread", "Cheese", "Fish", "Flowers"]

## Main colour of each produce kind, used for crate labels.
const PRODUCE_COLOURS: Array[Color] = [VERMILLION, CRUST_BROWN, YELLOW, BLUE, REDDISH_PURPLE]


## Draws produce [param kind] on [param canvas] centred on [param centre],
## fitting a square of [param size] pixels. [param spoiled] adds the rotten
## look. Resets the canvas transform afterwards.
static func draw_produce(canvas: CanvasItem, kind: int, centre: Vector2, size: float, spoiled: bool = false) -> void:
	canvas.draw_set_transform(centre, 0.0, Vector2.ONE * size / DESIGN_SIZE)
	match kind:
		SortingRules.Produce.APPLE: _draw_apple(canvas, spoiled)
		SortingRules.Produce.BREAD: _draw_bread(canvas, spoiled)
		SortingRules.Produce.CHEESE: _draw_cheese(canvas, spoiled)
		SortingRules.Produce.FISH: _draw_fish(canvas, spoiled)
		SortingRules.Produce.FLOWER: _draw_flower(canvas, spoiled)
		_: push_warning("SortingIcons: unknown produce kind %d" % kind)
	if spoiled:
		_draw_rot(canvas)
	canvas.draw_set_transform(Vector2.ZERO)


## Draws the bin's emblem (a rotten core with stink lines) the same way.
static func draw_bin_emblem(canvas: CanvasItem, centre: Vector2, size: float) -> void:
	canvas.draw_set_transform(centre, 0.0, Vector2.ONE * size / DESIGN_SIZE)
	# An apple core: narrow middle, bulging ends, all in the spoiled colours.
	_outlined_polygon(canvas, _ellipse_points(Vector2(0, -22), Vector2(24, 12)), _rotten(VERMILLION))
	_outlined_rect(canvas, Rect2(-8, -14, 16, 30), _rotten(YELLOW))
	_outlined_polygon(canvas, _ellipse_points(Vector2(0, 24), Vector2(22, 12)), _rotten(VERMILLION))
	_draw_rot(canvas)
	canvas.draw_set_transform(Vector2.ZERO)


## Display name of produce [param kind] ("" for unknown kinds).
static func name_of(kind: int) -> String:
	return PRODUCE_NAMES[kind] if kind >= 0 and kind < PRODUCE_NAMES.size() else ""


## Label colour of produce [param kind] (white for unknown kinds).
static func colour_of(kind: int) -> Color:
	return PRODUCE_COLOURS[kind] if kind >= 0 and kind < PRODUCE_COLOURS.size() else Color.WHITE


# --- Produce -----------------------------------------------------------------

static func _draw_apple(canvas: CanvasItem, spoiled: bool) -> void:
	var body: Color = _tinted(VERMILLION, spoiled)
	# Two overlapping lobes give the classic apple dip at the top.
	_outlined_polygon(canvas, _apple_points(), body)
	canvas.draw_line(Vector2(0, -26), Vector2(4, -44), OUTLINE_COLOUR, THICK_STROKE, true)
	_outlined_polygon(canvas, _leaf_points(Vector2(28, -46), Vector2(4, -36), 9.0), _tinted(BLUISH_GREEN, spoiled))
	canvas.draw_circle(Vector2(-16, -8), 6.0, _tinted(HIGHLIGHT_COLOUR, spoiled), true, -1.0, true)


static func _draw_bread(canvas: CanvasItem, spoiled: bool) -> void:
	_outlined_polygon(canvas, _ellipse_points(Vector2(0, 4), Vector2(44, 28)), _tinted(CRUST_BROWN, spoiled))
	_outlined_polygon(canvas, _ellipse_points(Vector2(0, -2), Vector2(38, 20)), _tinted(ORANGE, spoiled), false)
	# Diagonal score marks across the top of the loaf.
	for offset: float in [-22.0, 0.0, 22.0]:
		canvas.draw_line(Vector2(offset - 8, 10), Vector2(offset + 8, -12), _tinted(CRUST_BROWN.darkened(0.35), spoiled), THICK_STROKE, true)


static func _draw_cheese(canvas: CanvasItem, spoiled: bool) -> void:
	var wedge: PackedVector2Array = PackedVector2Array([Vector2(-44, 30), Vector2(40, 30), Vector2(40, -8), Vector2(-44, 0)])
	_outlined_polygon(canvas, PackedVector2Array([Vector2(-44, 0), Vector2(40, -8), Vector2(28, -30)]), _tinted(YELLOW.lightened(0.35), spoiled))
	_outlined_polygon(canvas, wedge, _tinted(YELLOW, spoiled))
	for hole: Vector3 in [Vector3(-22, 14, 7), Vector3(4, 8, 5), Vector3(22, 18, 8)]:
		canvas.draw_circle(Vector2(hole.x, hole.y), hole.z, _tinted(ORANGE, spoiled), true, -1.0, true)


static func _draw_fish(canvas: CanvasItem, spoiled: bool) -> void:
	var body: Color = _tinted(BLUE, spoiled)
	_outlined_polygon(canvas, PackedVector2Array([Vector2(22, 0), Vector2(46, -22), Vector2(46, 22)]), _tinted(SKY_BLUE, spoiled))
	_outlined_polygon(canvas, _ellipse_points(Vector2(-6, 0), Vector2(36, 20)), body)
	# Belly stripe, gill line and eye.
	_outlined_polygon(canvas, _ellipse_points(Vector2(-8, 8), Vector2(24, 7)), _tinted(SKY_BLUE, spoiled), false)
	canvas.draw_arc(Vector2(-22, 0), 12.0, -PI * 0.4, PI * 0.4, CURVE_SEGMENTS / 2, OUTLINE_COLOUR, OUTLINE_WIDTH, true)
	canvas.draw_circle(Vector2(-30, -6), 5.0, HIGHLIGHT_COLOUR, true, -1.0, true)
	canvas.draw_circle(Vector2(-30, -6), 2.5, OUTLINE_COLOUR, true, -1.0, true)


static func _draw_flower(canvas: CanvasItem, spoiled: bool) -> void:
	canvas.draw_line(Vector2(0, 0), Vector2(0, 46), _tinted(BLUISH_GREEN, spoiled), THICK_STROKE, true)
	_outlined_polygon(canvas, _leaf_points(Vector2(22, 26), Vector2(2, 36), 7.0), _tinted(BLUISH_GREEN, spoiled))
	var petal_count: int = 5
	for i: int in petal_count:
		var angle: float = -PI / 2.0 + TAU * i / petal_count
		var petal_centre: Vector2 = Vector2(0, -12) + Vector2.from_angle(angle) * 18.0
		_outlined_polygon(canvas, _ellipse_points(petal_centre, Vector2(13, 13)), _tinted(REDDISH_PURPLE, spoiled))
	_outlined_polygon(canvas, _ellipse_points(Vector2(0, -12), Vector2(10, 10)), _tinted(YELLOW, spoiled))


## Mould spots on the item and wavy stink lines rising above it.
static func _draw_rot(canvas: CanvasItem) -> void:
	for spot: Vector3 in [Vector3(-12, 4, 6), Vector3(10, 12, 4.5), Vector3(4, -6, 3.5)]:
		canvas.draw_circle(Vector2(spot.x, spot.y), spot.z, MOULD_COLOUR, true, -1.0, true)
	for x: float in [-18.0, 0.0, 18.0]:
		canvas.draw_polyline(_wave(Vector2(x, -36), Vector2(x, -58)), STINK_COLOUR, OUTLINE_WIDTH + 1.0, true)


# --- Drawing helpers ---------------------------------------------------------

static func _tinted(colour: Color, spoiled: bool) -> Color:
	return _rotten(colour) if spoiled else colour


static func _rotten(colour: Color) -> Color:
	return colour.lerp(SPOILED_TINT, SPOILED_TINT_STRENGTH)


static func _outlined_rect(canvas: CanvasItem, rect: Rect2, colour: Color) -> void:
	canvas.draw_rect(rect, colour, true)
	canvas.draw_rect(rect, OUTLINE_COLOUR, false, OUTLINE_WIDTH)


static func _outlined_polygon(canvas: CanvasItem, points: PackedVector2Array, colour: Color, outlined: bool = true) -> void:
	canvas.draw_colored_polygon(points, colour)
	if outlined:
		var closed: PackedVector2Array = points.duplicate()
		closed.append(points[0])
		canvas.draw_polyline(closed, OUTLINE_COLOUR, OUTLINE_WIDTH, true)


static func _ellipse_points(centre: Vector2, radii: Vector2) -> PackedVector2Array:
	var points: PackedVector2Array = []
	for i: int in CURVE_SEGMENTS:
		var angle: float = TAU * i / CURVE_SEGMENTS
		points.append(centre + Vector2(cos(angle) * radii.x, sin(angle) * radii.y))
	return points


## A round apple: a circle whose top is pulled down in the middle.
static func _apple_points() -> PackedVector2Array:
	var points: PackedVector2Array = []
	var radius: float = 38.0
	var dip_depth: float = 10.0
	for i: int in CURVE_SEGMENTS:
		var angle: float = TAU * i / CURVE_SEGMENTS
		var point: Vector2 = Vector2(cos(angle) * radius, sin(angle) * radius * 0.92 + 6.0)
		# Near the top (sin(angle) close to -1) the outline dips towards the stem.
		var top_closeness: float = maxf(0.0, -sin(angle))
		point.y += pow(top_closeness, 8.0) * dip_depth
		points.append(point)
	return points


## A pointed leaf shape from [param tip] to [param base], at most
## [param half_width] either side of the axis.
static func _leaf_points(tip: Vector2, base: Vector2, half_width: float) -> PackedVector2Array:
	var axis: Vector2 = base - tip
	var normal: Vector2 = axis.orthogonal().normalized()
	var left: PackedVector2Array = []
	var right: PackedVector2Array = []
	var steps: int = CURVE_SEGMENTS / 2
	for i: int in range(steps + 1):
		var t: float = float(i) / steps
		var width: float = sin(PI * t) * half_width
		left.append(tip + axis * t + normal * width)
		right.append(tip + axis * t - normal * width)
	right.reverse()
	return left + right


## A short vertical squiggle from [param bottom] up to [param top].
static func _wave(bottom: Vector2, top: Vector2) -> PackedVector2Array:
	var points: PackedVector2Array = []
	var steps: int = CURVE_SEGMENTS / 4
	var amplitude: float = 4.0
	for i: int in range(steps + 1):
		var t: float = float(i) / steps
		points.append(bottom.lerp(top, t) + Vector2(sin(t * TAU) * amplitude, 0.0))
	return points
