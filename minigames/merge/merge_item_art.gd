## Procedural drawings of the Tinker Bench crafting chain (no image assets).
##
## Every tier has its own silhouette AND colour, and a small number badge,
## so the chain reads for colour-blind players too. Colours come from the
## Okabe-Ito palette, which stays distinguishable under the common forms of
## colour blindness:
## 1 nail (grey), 2 hex nut (yellow), 3 plank (orange), 4 gear (sky blue),
## 5 toolbox (vermillion), 6 chair (green), 7 desk lamp (pink-purple),
## 8 cottage (deep blue, the masterpiece).
## Used by [MergeItemView] (bench items) and [MergeOrderCard] (order icons).
## Shape proportions inside the _draw_* functions are fractions of the item
## [code]radius[/code], written inline: they are artwork, not tunables.
class_name MergeItemArt
extends RefCounted

## Body colour per tier (index = tier; index 0 unused).
const TIER_COLOURS: Array[Color] = [
	Color(0.0, 0.0, 0.0, 0.0),
	Color(0.71, 0.74, 0.78),  # nail: steel grey
	Color(0.94, 0.89, 0.26),  # nut: brass yellow
	Color(0.9, 0.62, 0.0),  # plank: wood orange
	Color(0.34, 0.71, 0.91),  # gear: sky blue
	Color(0.84, 0.37, 0.0),  # toolbox: vermillion
	Color(0.0, 0.62, 0.45),  # chair: bluish green
	Color(0.8, 0.47, 0.65),  # lamp: reddish purple
	Color(0.0, 0.45, 0.7),  # cottage: deep blue
]

## Outline darkness relative to the body colour.
const OUTLINE_DARKEN: float = 0.55

## Outline thickness as a fraction of the radius.
const OUTLINE_WIDTH_RATIO: float = 0.06

## Thinnest outline in pixels, so small order icons stay crisp.
const MIN_OUTLINE_WIDTH: float = 1.5

## Pale detail colour (holes, grain, windows).
const DETAIL_COLOUR: Color = Color(1.0, 0.97, 0.9)

## Soft disc behind each item (tinted by the tier colour) so items pop off the bench.
const BACKING_ALPHA: float = 0.28

## Number badge fill and text colours.
const BADGE_FILL_COLOUR: Color = Color(1.0, 1.0, 1.0)
const BADGE_TEXT_COLOUR: Color = Color(0.2, 0.14, 0.1)

## Number badge size and position, as fractions of the radius.
const BADGE_RADIUS_RATIO: float = 0.27
const BADGE_OFFSET_RATIO: Vector2 = Vector2(0.66, 0.62)

## Badge number font size, as a fraction of the radius.
const BADGE_FONT_RATIO: float = 0.36

## Gold star on the masterpiece.
const STAR_COLOUR: Color = Color(1.0, 0.82, 0.2)

## Points on a circle for round shapes.
const ROUND_SEGMENTS: int = 28

## Teeth on the gear.
const GEAR_TEETH: int = 8


## Body colour of [param tier] (for effects that match the item).
static func colour_for_tier(tier: int) -> Color:
	return TIER_COLOURS[clampi(tier, 1, TIER_COLOURS.size() - 1)]


## Draws the item of [param tier] centred on [param centre] with half-size
## [param radius] onto [param canvas]. [param show_badge] adds the tier number.
static func draw_item(canvas: CanvasItem, tier: int, centre: Vector2, radius: float, show_badge: bool = true) -> void:
	if tier < 1 or tier >= TIER_COLOURS.size():
		return
	var colour: Color = TIER_COLOURS[tier]
	canvas.draw_circle(centre, radius * 0.95, Color(colour, BACKING_ALPHA))
	match tier:
		1:
			_draw_nail(canvas, centre, radius, colour)
		2:
			_draw_nut(canvas, centre, radius, colour)
		3:
			_draw_plank(canvas, centre, radius, colour)
		4:
			_draw_gear(canvas, centre, radius, colour)
		5:
			_draw_toolbox(canvas, centre, radius, colour)
		6:
			_draw_chair(canvas, centre, radius, colour)
		7:
			_draw_lamp(canvas, centre, radius, colour)
		_:
			_draw_cottage(canvas, centre, radius, colour)
	if show_badge:
		_draw_badge(canvas, tier, centre, radius)


# --- Shapes --------------------------------------------------------------------

static func _draw_nail(canvas: CanvasItem, c: Vector2, r: float, colour: Color) -> void:
	var angle: float = -PI / 4.0
	var shank: PackedVector2Array = _rotated([
		Vector2(-0.12, -0.5), Vector2(0.12, -0.5), Vector2(0.12, 0.45), Vector2(0.0, 0.75), Vector2(-0.12, 0.45),
	], c, r, angle)
	_outlined(canvas, shank, colour, r)
	var head: PackedVector2Array = _rotated([
		Vector2(-0.42, -0.72), Vector2(0.42, -0.72), Vector2(0.42, -0.5), Vector2(-0.42, -0.5),
	], c, r, angle)
	_outlined(canvas, head, colour.darkened(0.12), r)


static func _draw_nut(canvas: CanvasItem, c: Vector2, r: float, colour: Color) -> void:
	var hexagon: PackedVector2Array = []
	for i: int in 6:
		hexagon.append(c + Vector2.from_angle(TAU * float(i) / 6.0) * r * 0.72)
	_outlined(canvas, hexagon, colour, r)
	_outlined(canvas, _circle(c, r * 0.3), DETAIL_COLOUR, r)


static func _draw_plank(canvas: CanvasItem, c: Vector2, r: float, colour: Color) -> void:
	var angle: float = -0.35
	_outlined(canvas, _rotated([Vector2(-0.82, -0.28), Vector2(0.82, -0.28), Vector2(0.82, 0.28), Vector2(-0.82, 0.28)], c, r, angle), colour, r)
	# Wood grain and two nail heads.
	var grain_colour: Color = colour.darkened(0.3)
	var grain: PackedVector2Array = _rotated([Vector2(-0.6, -0.06), Vector2(0.35, -0.06)], c, r, angle)
	canvas.draw_line(grain[0], grain[1], grain_colour, maxf(1.0, r * 0.05))
	grain = _rotated([Vector2(-0.3, 0.12), Vector2(0.6, 0.12)], c, r, angle)
	canvas.draw_line(grain[0], grain[1], grain_colour, maxf(1.0, r * 0.05))
	for spot: Vector2 in _rotated([Vector2(-0.68, 0.0), Vector2(0.68, 0.0)], c, r, angle):
		canvas.draw_circle(spot, r * 0.07, grain_colour)


static func _draw_gear(canvas: CanvasItem, c: Vector2, r: float, colour: Color) -> void:
	var outline: PackedVector2Array = []
	var steps_per_tooth: int = 4
	for i: int in GEAR_TEETH * steps_per_tooth:
		var angle: float = TAU * float(i) / float(GEAR_TEETH * steps_per_tooth)
		# Two outer points then two inner points per tooth make square teeth.
		var outer: bool = i % steps_per_tooth < 2
		outline.append(c + Vector2.from_angle(angle) * r * (0.8 if outer else 0.6))
	_outlined(canvas, outline, colour, r)
	_outlined(canvas, _circle(c, r * 0.24), DETAIL_COLOUR, r)


static func _draw_toolbox(canvas: CanvasItem, c: Vector2, r: float, colour: Color) -> void:
	var handle_colour: Color = colour.darkened(OUTLINE_DARKEN)
	var handle: PackedVector2Array = _rotated([Vector2(-0.3, -0.25), Vector2(-0.3, -0.55), Vector2(0.3, -0.55), Vector2(0.3, -0.25)], c, r, 0.0)
	canvas.draw_polyline(handle, handle_colour, maxf(MIN_OUTLINE_WIDTH, r * 0.12), true)
	_outlined(canvas, _rotated([Vector2(-0.78, -0.28), Vector2(0.78, -0.28), Vector2(0.72, 0.6), Vector2(-0.72, 0.6)], c, r, 0.0), colour, r)
	_outlined(canvas, _rotated([Vector2(-0.78, -0.28), Vector2(0.78, -0.28), Vector2(0.78, -0.06), Vector2(-0.78, -0.06)], c, r, 0.0), colour.lightened(0.2), r)
	_outlined(canvas, _rotated([Vector2(-0.12, -0.12), Vector2(0.12, -0.12), Vector2(0.12, 0.1), Vector2(-0.12, 0.1)], c, r, 0.0), DETAIL_COLOUR, r)


static func _draw_chair(canvas: CanvasItem, c: Vector2, r: float, colour: Color) -> void:
	var dark: Color = colour.darkened(0.2)
	# Back legs and back rest, then seat, then front legs.
	_outlined(canvas, _rotated([Vector2(0.22, -0.78), Vector2(0.4, -0.78), Vector2(0.4, 0.75), Vector2(0.22, 0.75)], c, r, 0.0), dark, r)
	_outlined(canvas, _rotated([Vector2(-0.4, -0.78), Vector2(-0.22, -0.78), Vector2(-0.22, 0.75), Vector2(-0.4, 0.75)], c, r, 0.0), dark, r)
	_outlined(canvas, _rotated([Vector2(-0.4, -0.7), Vector2(0.4, -0.7), Vector2(0.4, -0.3), Vector2(-0.4, -0.3)], c, r, 0.0), colour, r)
	_outlined(canvas, _rotated([Vector2(-0.62, 0.02), Vector2(0.62, 0.02), Vector2(0.5, 0.22), Vector2(-0.5, 0.22)], c, r, 0.0), colour, r)
	_outlined(canvas, _rotated([Vector2(-0.56, 0.2), Vector2(-0.42, 0.2), Vector2(-0.42, 0.78), Vector2(-0.56, 0.78)], c, r, 0.0), colour, r)
	_outlined(canvas, _rotated([Vector2(0.42, 0.2), Vector2(0.56, 0.2), Vector2(0.56, 0.78), Vector2(0.42, 0.78)], c, r, 0.0), colour, r)


static func _draw_lamp(canvas: CanvasItem, c: Vector2, r: float, colour: Color) -> void:
	var metal: Color = colour.darkened(0.35)
	_outlined(canvas, _ellipse(c + Vector2(0.0, 0.66) * r, Vector2(0.5, 0.14) * r), metal, r)
	_outlined(canvas, _rotated([Vector2(-0.07, -0.2), Vector2(0.07, -0.2), Vector2(0.07, 0.62), Vector2(-0.07, 0.62)], c, r, 0.0), metal, r)
	# Warm glow under the shade.
	canvas.draw_circle(c + Vector2(0.0, -0.12) * r, r * 0.2, DETAIL_COLOUR)
	_outlined(canvas, _rotated([Vector2(-0.3, -0.78), Vector2(0.3, -0.78), Vector2(0.62, -0.15), Vector2(-0.62, -0.15)], c, r, 0.0), colour, r)


static func _draw_cottage(canvas: CanvasItem, c: Vector2, r: float, colour: Color) -> void:
	_outlined(canvas, _rotated([Vector2(-0.6, -0.12), Vector2(0.6, -0.12), Vector2(0.6, 0.72), Vector2(-0.6, 0.72)], c, r, 0.0), colour, r)
	_outlined(canvas, _rotated([Vector2(0.0, -0.8), Vector2(0.8, -0.08), Vector2(-0.8, -0.08)], c, r, 0.0), colour.darkened(0.25), r)
	_outlined(canvas, _rotated([Vector2(-0.16, 0.28), Vector2(0.16, 0.28), Vector2(0.16, 0.72), Vector2(-0.16, 0.72)], c, r, 0.0), DETAIL_COLOUR, r)
	_outlined(canvas, _star(c + Vector2(0.0, -0.36) * r, r * 0.2), STAR_COLOUR, r)


static func _draw_badge(canvas: CanvasItem, tier: int, c: Vector2, r: float) -> void:
	var badge_centre: Vector2 = c + BADGE_OFFSET_RATIO * r
	var badge_radius: float = r * BADGE_RADIUS_RATIO
	_outlined(canvas, _circle(badge_centre, badge_radius), BADGE_FILL_COLOUR, r)
	var font: Font = ThemeDB.fallback_font
	var font_size: int = maxi(8, int(r * BADGE_FONT_RATIO))
	var text: String = str(tier)
	var text_size: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size)
	# Baseline sits below the centre by about a third of the font size.
	var baseline: Vector2 = badge_centre + Vector2(-text_size.x / 2.0, font.get_ascent(font_size) / 2.0 - font_size * 0.12)
	canvas.draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, BADGE_TEXT_COLOUR)


# --- Helpers -------------------------------------------------------------------

## Filled polygon with a darker outline sized to the item.
static func _outlined(canvas: CanvasItem, points: PackedVector2Array, fill: Color, r: float) -> void:
	canvas.draw_colored_polygon(points, fill)
	var closed: PackedVector2Array = points.duplicate()
	closed.append(points[0])
	canvas.draw_polyline(closed, fill.darkened(OUTLINE_DARKEN), maxf(MIN_OUTLINE_WIDTH, r * OUTLINE_WIDTH_RATIO), true)


## Unit-space points (fractions of [param r]) rotated by [param angle] and
## placed around [param c].
static func _rotated(unit_points: Array[Vector2], c: Vector2, r: float, angle: float) -> PackedVector2Array:
	var result: PackedVector2Array = []
	for point: Vector2 in unit_points:
		result.append(c + point.rotated(angle) * r)
	return result


static func _circle(c: Vector2, radius: float) -> PackedVector2Array:
	return _ellipse(c, Vector2(radius, radius))


static func _ellipse(c: Vector2, radii: Vector2) -> PackedVector2Array:
	var points: PackedVector2Array = []
	for i: int in ROUND_SEGMENTS:
		var angle: float = TAU * float(i) / float(ROUND_SEGMENTS)
		points.append(c + Vector2(cos(angle) * radii.x, sin(angle) * radii.y))
	return points


static func _star(c: Vector2, outer_radius: float) -> PackedVector2Array:
	var points: PackedVector2Array = []
	var star_points: int = 5
	var inner_ratio: float = 0.45
	for i: int in star_points * 2:
		var angle: float = -PI / 2.0 + TAU * float(i) / float(star_points * 2)
		points.append(c + Vector2.from_angle(angle) * (outer_radius if i % 2 == 0 else outer_radius * inner_ratio))
	return points


## Public star outline for HUD widgets (the star bar) so all stars match.
static func star_points(c: Vector2, outer_radius: float) -> PackedVector2Array:
	return _star(c, outer_radius)


## Public filled-and-outlined polygon helper for the other Tinker Bench widgets.
static func draw_outlined_polygon(canvas: CanvasItem, points: PackedVector2Array, fill: Color, outline_width: float) -> void:
	canvas.draw_colored_polygon(points, fill)
	var closed: PackedVector2Array = points.duplicate()
	closed.append(points[0])
	canvas.draw_polyline(closed, fill.darkened(OUTLINE_DARKEN), outline_width, true)
