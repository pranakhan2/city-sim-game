## One treat on the Café Match board, drawn procedurally.
##
## Every kind has its own silhouette AND colour so the board stays readable
## for colour-blind players: macaron (circle), cake slice (triangle), jelly
## cube (square), donut (ring), coffee bean (oval) and star cookie (star).
## Specials add an overlay: stripes for line clearers, a gold halo for the
## area treat, and a sprinkle ball for the colour clearer.
## Created and moved around by [Match3BoardView]; origin is the piece centre.
## Shape proportions in the _draw_* functions are written inline as fractions
## of [member radius]: they are artwork, not tunables, and read best in place.
class_name Match3PieceView
extends Node2D

## Treat kinds, in the order [Match3Board] numbers them.
enum Kind { MACARON, CAKE_SLICE, JELLY_CUBE, DONUT, COFFEE_BEAN, STAR_COOKIE }

## Body colour per kind (index = kind). Chosen to differ in brightness too.
const KIND_COLOURS: Array[Color] = [
	Color(0.94, 0.45, 0.58),  # macaron: raspberry pink
	Color(0.99, 0.82, 0.25),  # cake slice: lemon yellow
	Color(0.37, 0.77, 0.42),  # jelly cube: mint green
	Color(0.32, 0.56, 0.93),  # donut: blueberry glaze
	Color(0.55, 0.34, 0.2),  # coffee bean: roast brown
	Color(0.66, 0.42, 0.88),  # star cookie: plum purple
]

## Colour used for effects of the colour clearer (it has no kind).
const COLOUR_CLEARER_COLOUR: Color = Color(1.0, 1.0, 1.0)

## Cream filling / icing detail colour.
const CREAM_COLOUR: Color = Color(1.0, 0.96, 0.86)

## Soft shadow under every piece.
const SHADOW_COLOUR: Color = Color(0.0, 0.0, 0.0, 0.18)

## Where the flat shadow sits below the centre, as a fraction of the radius.
const SHADOW_OFFSET_RATIO: float = 0.78

## Size of the flat shadow ellipse, as fractions of the radius.
const SHADOW_RADII_RATIO: Vector2 = Vector2(0.8, 0.22)

## Outline darkness relative to the body colour.
const OUTLINE_DARKEN: float = 0.45

## Outline thickness as a fraction of the radius.
const OUTLINE_WIDTH_RATIO: float = 0.07

## Shiny highlight colour.
const HIGHLIGHT_COLOUR: Color = Color(1.0, 1.0, 1.0, 0.45)

## Stripe colour for line clearers.
const STRIPE_COLOUR: Color = Color(1.0, 1.0, 1.0, 0.95)

## Gold halo of the area treat.
const HALO_COLOUR: Color = Color(1.0, 0.84, 0.25)

## Base of the sprinkle ball (colour clearer).
const SPRINKLE_BALL_COLOUR: Color = Color(0.3, 0.2, 0.16)

## How fast special overlays shimmer / spin (radians per second).
const SPECIAL_ANIMATION_SPEED: float = 2.5

## Number of sprinkles on the colour clearer.
const SPRINKLE_COUNT: int = 12

## Treat kind (0..5) or [constant Match3Board.COLOUR_KIND].
var kind: int = 0:
	set(value):
		kind = value
		queue_redraw()

## A [enum Match3Board.Special] value.
var special: int = Match3Board.Special.NONE:
	set(value):
		special = value
		set_process(special != Match3Board.Special.NONE)
		queue_redraw()

## Size of the piece (distance from centre to edge of the body).
var radius: float = 38.0

## The board piece id this view follows.
var piece_id: int = 0

var _animation_time: float = 0.0


func _ready() -> void:
	set_process(special != Match3Board.Special.NONE)


func _process(delta: float) -> void:
	# Only specials animate, so ordinary pieces cost nothing per frame.
	_animation_time += delta
	queue_redraw()


## Body colour of a kind (white for the colour clearer). Used for effects.
static func colour_for_kind(piece_kind: int) -> Color:
	if piece_kind < 0 or piece_kind >= KIND_COLOURS.size():
		return COLOUR_CLEARER_COLOUR
	return KIND_COLOURS[piece_kind]


func _draw() -> void:
	# A flat contact shadow, like a treat sitting on a table.
	var shadow: PackedVector2Array = Match3Shapes.ellipse(Vector2(0, radius * SHADOW_OFFSET_RATIO), radius * SHADOW_RADII_RATIO)
	draw_colored_polygon(shadow, SHADOW_COLOUR)
	if special == Match3Board.Special.COLOUR:
		_draw_sprinkle_ball()
		return
	if special == Match3Board.Special.AREA:
		_draw_halo()
	_draw_body()
	if special == Match3Board.Special.LINE_ROW:
		_draw_stripes(true)
	elif special == Match3Board.Special.LINE_COLUMN:
		_draw_stripes(false)


func _outline_colour() -> Color:
	return colour_for_kind(kind).darkened(OUTLINE_DARKEN)


func _outline_width() -> float:
	return radius * OUTLINE_WIDTH_RATIO


func _draw_body() -> void:
	match kind:
		Kind.MACARON:
			_draw_macaron()
		Kind.CAKE_SLICE:
			_draw_cake_slice()
		Kind.JELLY_CUBE:
			_draw_jelly_cube()
		Kind.DONUT:
			_draw_donut()
		Kind.COFFEE_BEAN:
			_draw_coffee_bean()
		Kind.STAR_COOKIE:
			_draw_star_cookie()


func _draw_macaron() -> void:
	var body: Color = colour_for_kind(kind)
	var shell: PackedVector2Array = Match3Shapes.ellipse(Vector2.ZERO, Vector2(radius, radius * 0.86))
	Match3Shapes.draw_outlined(self, shell, body, _outline_colour(), _outline_width())
	# Cream filling band between the two shells.
	var band_height: float = radius * 0.26
	draw_rect(Rect2(-radius * 0.9, -band_height / 2.0, radius * 1.8, band_height), CREAM_COLOUR)
	draw_line(Vector2(-radius * 0.9, -band_height / 2.0), Vector2(radius * 0.9, -band_height / 2.0), _outline_colour(), _outline_width() * 0.6)
	draw_line(Vector2(-radius * 0.9, band_height / 2.0), Vector2(radius * 0.9, band_height / 2.0), _outline_colour(), _outline_width() * 0.6)
	draw_circle(Vector2(-radius * 0.35, -radius * 0.5), radius * 0.16, HIGHLIGHT_COLOUR)


func _draw_cake_slice() -> void:
	var body: Color = colour_for_kind(kind)
	var slice: PackedVector2Array = Match3Shapes.wedge(Vector2(0, radius * 0.08), radius, radius * 0.9)
	Match3Shapes.draw_outlined(self, slice, body, _outline_colour(), _outline_width())
	# Cream layer through the middle of the sponge.
	var layer_y: float = radius * 0.35
	draw_line(Vector2(-radius * 0.55, layer_y), Vector2(radius * 0.55, layer_y), CREAM_COLOUR, radius * 0.16)
	# Cherry on the tip.
	draw_circle(Vector2(0, -radius * 0.82), radius * 0.2, Color(0.85, 0.15, 0.2))
	draw_circle(Vector2(-radius * 0.06, -radius * 0.88), radius * 0.06, HIGHLIGHT_COLOUR)


func _draw_jelly_cube() -> void:
	var body: Color = colour_for_kind(kind)
	var cube: PackedVector2Array = Match3Shapes.rounded_square(Vector2.ZERO, radius * 0.85, radius * 0.25)
	Match3Shapes.draw_outlined(self, cube, body, _outline_colour(), _outline_width())
	var shine: PackedVector2Array = Match3Shapes.rounded_square(Vector2(-radius * 0.3, -radius * 0.3), radius * 0.2, radius * 0.08)
	draw_colored_polygon(shine, HIGHLIGHT_COLOUR)


func _draw_donut() -> void:
	var body: Color = colour_for_kind(kind)
	var ring_radius: float = radius * 0.64
	var ring_width: float = radius * 0.66
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, Match3Shapes.ROUND_SEGMENTS, _outline_colour(), _outline_width(), true)
	draw_arc(Vector2.ZERO, ring_radius, 0.0, TAU, Match3Shapes.ROUND_SEGMENTS, body, ring_width, true)
	draw_arc(Vector2.ZERO, radius * 0.3, 0.0, TAU, Match3Shapes.ROUND_SEGMENTS, _outline_colour(), _outline_width(), true)
	# A few cream sprinkles on the glaze.
	for i: int in 6:
		var angle: float = TAU * float(i) / 6.0 + 0.4
		var at: Vector2 = Vector2.from_angle(angle) * ring_radius
		var along: Vector2 = Vector2.from_angle(angle + 1.2) * radius * 0.1
		draw_line(at - along, at + along, CREAM_COLOUR, radius * 0.08)


func _draw_coffee_bean() -> void:
	var body: Color = colour_for_kind(kind)
	var tilt: float = -0.5
	var bean: PackedVector2Array = Match3Shapes.ellipse(Vector2.ZERO, Vector2(radius * 0.7, radius * 0.95), tilt)
	Match3Shapes.draw_outlined(self, bean, body, _outline_colour(), _outline_width())
	# The S-shaped crease down the middle of a bean.
	var crease: PackedVector2Array = []
	for i: int in 9:
		var t: float = float(i) / 8.0 - 0.5
		var point: Vector2 = Vector2(sin(t * TAU) * radius * 0.12, t * radius * 1.5)
		crease.append(point.rotated(tilt))
	draw_polyline(crease, CREAM_COLOUR.darkened(0.2), radius * 0.1, true)
	draw_circle(Vector2(-radius * 0.3, -radius * 0.35), radius * 0.12, HIGHLIGHT_COLOUR)


func _draw_star_cookie() -> void:
	var body: Color = colour_for_kind(kind)
	var cookie: PackedVector2Array = Match3Shapes.star(Vector2(0, radius * 0.05), radius * 1.05, 0.55)
	Match3Shapes.draw_outlined(self, cookie, body, _outline_colour(), _outline_width())
	draw_circle(Vector2(0, radius * 0.05), radius * 0.2, CREAM_COLOUR)


func _draw_stripes(horizontal: bool) -> void:
	# Two bold stripes with arrow tips that point the way the clear will go.
	var axis: Vector2 = Vector2.RIGHT if horizontal else Vector2.DOWN
	var across: Vector2 = Vector2(axis.y, axis.x)
	var shimmer: float = 0.85 + 0.15 * sin(_animation_time * SPECIAL_ANIMATION_SPEED * 2.0)
	var colour: Color = Color(STRIPE_COLOUR, STRIPE_COLOUR.a * shimmer)
	for side: float in [-1.0, 1.0]:
		var offset: Vector2 = across * side * radius * 0.28
		draw_line(offset - axis * radius * 0.75, offset + axis * radius * 0.75, _outline_colour(), radius * 0.2)
		draw_line(offset - axis * radius * 0.72, offset + axis * radius * 0.72, colour, radius * 0.11)
	for direction: float in [-1.0, 1.0]:
		var tip: Vector2 = axis * direction * radius * 1.12
		var base: Vector2 = axis * direction * radius * 0.82
		var arrow: PackedVector2Array = [tip, base + across * radius * 0.25, base - across * radius * 0.25]
		Match3Shapes.draw_outlined(self, arrow, colour, _outline_colour(), _outline_width() * 0.7)


func _draw_halo() -> void:
	var pulse: float = 0.5 + 0.5 * sin(_animation_time * SPECIAL_ANIMATION_SPEED * 2.0)
	var halo_radius: float = radius * (1.05 + 0.08 * pulse)
	draw_circle(Vector2.ZERO, halo_radius, Color(HALO_COLOUR, 0.35 + 0.25 * pulse))
	draw_arc(Vector2.ZERO, halo_radius, 0.0, TAU, Match3Shapes.ROUND_SEGMENTS, HALO_COLOUR.darkened(0.2), _outline_width() * 1.4, true)
	# Four little sparkles orbiting the treat.
	for i: int in 4:
		var angle: float = _animation_time * SPECIAL_ANIMATION_SPEED * 0.5 + TAU * float(i) / 4.0
		var sparkle: PackedVector2Array = Match3Shapes.star(Vector2.from_angle(angle) * radius * 1.02, radius * 0.18, 0.4)
		draw_colored_polygon(sparkle, Color.WHITE)


func _draw_sprinkle_ball() -> void:
	var ball: PackedVector2Array = Match3Shapes.ellipse(Vector2.ZERO, Vector2(radius * 0.92, radius * 0.92))
	Match3Shapes.draw_outlined(self, ball, SPRINKLE_BALL_COLOUR, Color.WHITE, _outline_width() * 1.3)
	# Sprinkles in every treat colour, slowly spinning: "any colour".
	for i: int in SPRINKLE_COUNT:
		var angle: float = _animation_time * SPECIAL_ANIMATION_SPEED * 0.4 + TAU * float(i) / float(SPRINKLE_COUNT)
		var ring: float = radius * (0.62 if i % 2 == 0 else 0.34)
		var at: Vector2 = Vector2.from_angle(angle) * ring
		var along: Vector2 = Vector2.from_angle(angle * 1.7 + float(i)) * radius * 0.12
		draw_line(at - along, at + along, KIND_COLOURS[i % KIND_COLOURS.size()], radius * 0.13)
	draw_circle(Vector2(-radius * 0.32, -radius * 0.38), radius * 0.16, HIGHLIGHT_COLOUR)
