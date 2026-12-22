## A mini-game's badge icon (cupcake, cards, gear, crate, block piece)
## drawn with simple shapes, so it needs no image files and matches
## everywhere it appears.
##
## Two ways to use it:
## - As a Control: [code]var icon := MinigameIcon.new(); icon.minigame_id = "match3"[/code]
##   (the Games list uses this).
## - From any other [CanvasItem]'s _draw via the static
##   [method draw_badge] (the city bakes the floating 3D markers this way,
##   see [MinigameMarkers]).
## Which icon and colour each mini-game gets is data: data/markers.json
## "icons"; the ring is the shared "play" accent colour from the same file.
## A badge can be drawn in three states (see [enum State]).
class_name MinigameIcon
extends Control

## How the badge is drawn.
## PLAYABLE: full colour. LOCKED: greyed out with a padlock (full game
## only). WARNING: amber ring and a "!" (the host building has no road).
enum State { PLAYABLE, LOCKED, WARNING }

## data/markers.json table.
const MARKERS_TABLE: String = "markers"

## Default size when used as a Control (a comfortable list icon).
const DEFAULT_SIZE: Vector2 = Vector2(56, 56)

## Badge layout as shares of the badge radius: white rim inside the ring,
## tinted disc, and the radius the icon drawing fits in.
const RIM_RATIO: float = 0.84
const DISC_RATIO: float = 0.76
const ICON_RATIO: float = 0.5

## How pale the disc behind the icon is (share of white mixed into the game colour).
const DISC_TINT_WHITE: float = 0.78

## Map-pin tail under the badge (3D markers): half width at the badge, and
## how far below the badge centre the tip reaches (shares of the radius).
const PIN_HALF_WIDTH: float = 0.42
const PIN_TOP: float = 0.78
const PIN_TIP: float = 1.38

## Fractions of a square texture used by a badge with a pin: radius and
## centre height, chosen so the pin tip still fits inside.
const PIN_BADGE_RADIUS: float = 0.355
const PIN_BADGE_CENTRE_Y: float = 0.4

## Outline drawn around icon shapes so they read at small sizes.
const OUTLINE_COLOUR: Color = Color(0.2, 0.17, 0.22)
const OUTLINE_WIDTH_RATIO: float = 0.06

## Fallbacks when markers.json lacks a value.
const DEFAULT_ACCENT: Color = Color(0.09, 0.71, 0.69)
const DEFAULT_ICON_COLOUR: Color = Color(0.6, 0.6, 0.65)

## Warning look and overlay (corner bubble) sizes/positions.
const WARNING_RING_COLOUR: Color = Color(1.0, 0.74, 0.15)
const WARNING_MARK_COLOUR: Color = Color(0.45, 0.2, 0.05)
const LOCK_BUBBLE_COLOUR: Color = Color(0.32, 0.34, 0.4)
const OVERLAY_RADIUS_RATIO: float = 0.36
const OVERLAY_OFFSET: Vector2 = Vector2(0.68, 0.62)

## How strongly LOCKED greys colours out (0 = untouched, 1 = fully grey).
const LOCKED_GREY: float = 0.75
const LOCKED_LIGHTEN: float = 0.15

## Icon names (data/markers.json "icons" -> "icon").
const ICON_TREAT: String = "treat"
const ICON_CARD: String = "card"
const ICON_GEAR: String = "gear"
const ICON_CRATE: String = "crate"
const ICON_BLOCK: String = "block"

## Fixed colours of icon details.
const WRAPPER_COLOUR: Color = Color(0.93, 0.74, 0.43)
const CHERRY_COLOUR: Color = Color(0.86, 0.13, 0.2)
const WOOD_COLOUR: Color = Color(0.74, 0.5, 0.27)
const APPLE_COLOUR: Color = Color(0.86, 0.2, 0.18)
const LEAF_COLOUR: Color = Color(0.32, 0.65, 0.3)
const CARD_FACE_COLOUR: Color = Color(1.0, 0.99, 0.95)

## Which mini-game to show (id from data/minigames.json).
@export var minigame_id: String = "":
	set(value):
		minigame_id = value
		queue_redraw()

## How to show it.
@export var state: State = State.PLAYABLE:
	set(value):
		state = value
		queue_redraw()

## Draw the map-pin version filling the control (used to bake the 3D
## marker textures) instead of a plain round badge.
@export var with_pin: bool = false:
	set(value):
		with_pin = value
		queue_redraw()


func _init() -> void:
	custom_minimum_size = DEFAULT_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _draw() -> void:
	if with_pin:
		draw_pin_badge(self, minf(size.x, size.y), minigame_id, state)
		return
	var radius: float = minf(size.x, size.y) / 2.0
	draw_badge(self, size / 2.0, radius, minigame_id, state, false)


# --- Shared drawing (static, usable from any CanvasItem) -----------------------------

## The shared "play" accent colour (data/markers.json "play_accent_colour").
static func get_accent_colour() -> Color:
	return UiStyle.colour("play")


## The icon name and colour for [param id]: {"icon": String, "colour": Color}.
static func get_icon_info(id: String) -> Dictionary:
	var icons: Dictionary = GameData.get_table(MARKERS_TABLE).get("icons", {})
	var entry: Dictionary = icons.get(id, {})
	return {
		"icon": String(entry.get("icon", "")),
		"colour": Color.from_string(String(entry.get("colour", "")), DEFAULT_ICON_COLOUR),
	}


## Draws the badge for mini-game [param id] on [param canvas] (call from
## its _draw): a round badge of [param radius] centred on [param centre],
## ring in the play accent colour, the icon inside, and the [param badge_state]
## overlay. With [param with_pin] a map-pin tail points down from it.
static func draw_badge(canvas: CanvasItem, centre: Vector2, radius: float, id: String, badge_state: State, with_pin: bool) -> void:
	var info: Dictionary = get_icon_info(id)
	var painter: BadgePainter = BadgePainter.new(canvas, centre, radius, badge_state == State.LOCKED)
	var ring: Color = WARNING_RING_COLOUR if badge_state == State.WARNING else get_accent_colour()
	if UiStyle.is_paper():
		# Ink silhouette behind the pin, matching the sticker outlines.
		var ink: Color = UiStyle.colour("ink")
		if with_pin:
			painter.polygon([Vector2(-PIN_HALF_WIDTH - 0.13, PIN_TOP - 0.05), Vector2(PIN_HALF_WIDTH + 0.13, PIN_TOP - 0.05), Vector2(0.0, PIN_TIP + 0.13)], ink, false)
		painter.circle(Vector2.ZERO, 1.08, ink, false)
	if with_pin:
		painter.polygon([Vector2(-PIN_HALF_WIDTH, PIN_TOP), Vector2(PIN_HALF_WIDTH, PIN_TOP), Vector2(0.0, PIN_TIP)], ring, false)
	painter.circle(Vector2.ZERO, 1.0, ring, false)
	painter.circle(Vector2.ZERO, RIM_RATIO, Color.WHITE if not UiStyle.is_lantern() else Color("#152d28"), false)
	var tint: Color = (info["colour"] as Color).lerp(Color.WHITE, DISC_TINT_WHITE)
	if UiStyle.is_lantern():
		tint = Color("#152d28")
	painter.circle(Vector2.ZERO, DISC_RATIO, tint, false)
	painter.scale = radius * ICON_RATIO
	_draw_icon(painter, String(info["icon"]), info["colour"], tint)
	painter.scale = radius
	match badge_state:
		State.LOCKED:
			_draw_lock_overlay(painter)
		State.WARNING:
			_draw_warning_overlay(painter)


## Draws a badge with a pin filling a square of [param side] pixels whose
## top-left is the origin (the layout the 3D marker textures use).
static func draw_pin_badge(canvas: CanvasItem, side: float, id: String, badge_state: State) -> void:
	var centre: Vector2 = Vector2(side / 2.0, side * PIN_BADGE_CENTRE_Y)
	draw_badge(canvas, centre, side * PIN_BADGE_RADIUS, id, badge_state, true)


static func _draw_icon(painter: BadgePainter, icon: String, colour: Color, background: Color) -> void:
	match icon:
		ICON_TREAT:
			_draw_treat(painter, colour)
		ICON_CARD:
			_draw_cards(painter, colour)
		ICON_GEAR:
			_draw_gear(painter, colour, background)
		ICON_CRATE:
			_draw_crate(painter, colour)
		ICON_BLOCK:
			_draw_block_piece(painter, colour)
		_:
			painter.circle(Vector2.ZERO, 0.6, colour, true)


## Match-3: a cupcake with a cherry.
static func _draw_treat(painter: BadgePainter, colour: Color) -> void:
	var wrapper: PackedVector2Array = [Vector2(-0.7, 0.05), Vector2(0.7, 0.05), Vector2(0.48, 0.85), Vector2(-0.48, 0.85)]
	painter.polygon(wrapper, WRAPPER_COLOUR, true)
	for x: float in [-0.25, 0.0, 0.25]:
		painter.line(Vector2(x * 1.4, 0.15), Vector2(x, 0.78), WRAPPER_COLOUR.darkened(0.3))
	for blob: Vector3 in [Vector3(-0.42, 0.0, 0.34), Vector3(0.42, 0.0, 0.34), Vector3(0.0, -0.25, 0.46)]:
		painter.circle(Vector2(blob.x, blob.y), blob.z, colour, true)
	painter.circle(Vector2(-0.12, -0.34), 0.12, colour.lightened(0.45), false)
	painter.line(Vector2(0.05, -0.72), Vector2(0.22, -0.95), LEAF_COLOUR)
	painter.circle(Vector2(0.03, -0.7), 0.17, CHERRY_COLOUR, true)


## Memory: two playing cards, the front one showing a heart.
static func _draw_cards(painter: BadgePainter, colour: Color) -> void:
	painter.polygon(_rotated_rect(Vector2(-0.28, 0.02), Vector2(0.95, 1.3), -0.3), colour.darkened(0.15), true)
	painter.polygon(_rotated_rect(Vector2(0.22, 0.0), Vector2(0.95, 1.3), 0.18), CARD_FACE_COLOUR, true)
	# Heart: two lobes and a point, tilted with the card.
	var heart_centre: Vector2 = Vector2(0.24, 0.02)
	painter.circle(heart_centre + Vector2(-0.14, -0.1).rotated(0.18), 0.17, colour, false)
	painter.circle(heart_centre + Vector2(0.14, -0.1).rotated(0.18), 0.17, colour, false)
	var tip: PackedVector2Array = []
	for point: Vector2 in [Vector2(-0.3, -0.04), Vector2(0.3, -0.04), Vector2(0.0, 0.32)]:
		tip.append(heart_centre + point.rotated(0.18))
	painter.polygon(tip, colour, false)


## Merge: a cog with a hole in the middle.
static func _draw_gear(painter: BadgePainter, colour: Color, background: Color) -> void:
	const TEETH: int = 8
	const OUTER: float = 0.88
	const INNER: float = 0.66
	const TOOTH_SHARE: float = 0.22
	var points: PackedVector2Array = []
	for tooth: int in TEETH:
		var angle: float = TAU * tooth / TEETH
		var half: float = TAU / TEETH * TOOTH_SHARE
		points.append(Vector2.from_angle(angle - half * 1.6) * INNER)
		points.append(Vector2.from_angle(angle - half) * OUTER)
		points.append(Vector2.from_angle(angle + half) * OUTER)
		points.append(Vector2.from_angle(angle + half * 1.6) * INNER)
	painter.polygon(points, colour, true)
	painter.circle(Vector2.ZERO, 0.28, background, true)


## Sorting: a wooden crate of produce.
static func _draw_crate(painter: BadgePainter, colour: Color) -> void:
	painter.circle(Vector2(-0.3, -0.22), 0.3, APPLE_COLOUR, true)
	painter.circle(Vector2(0.28, -0.2), 0.3, colour, true)
	painter.line(Vector2(-0.3, -0.5), Vector2(-0.18, -0.68), LEAF_COLOUR)
	var crate: PackedVector2Array = [Vector2(-0.78, -0.05), Vector2(0.78, -0.05), Vector2(0.78, 0.82), Vector2(-0.78, 0.82)]
	painter.polygon(crate, WOOD_COLOUR, true)
	for y: float in [0.24, 0.53]:
		painter.line(Vector2(-0.78, y), Vector2(0.78, y), WOOD_COLOUR.darkened(0.35))


## Blocks: a T-shaped piece of four bevelled squares.
static func _draw_block_piece(painter: BadgePainter, colour: Color) -> void:
	const CELL: float = 0.5
	var cells: Array[Vector2] = [Vector2(-1.5, -1.0), Vector2(-0.5, -1.0), Vector2(0.5, -1.0), Vector2(-0.5, 0.0)]
	for cell: Vector2 in cells:
		var top_left: Vector2 = cell * CELL + Vector2(0.0, 0.25)
		var square: PackedVector2Array = [top_left, top_left + Vector2(CELL, 0.0), top_left + Vector2(CELL, CELL), top_left + Vector2(0.0, CELL)]
		painter.polygon(square, colour, true)
		var shine: PackedVector2Array = [top_left + Vector2(0.08, 0.08), top_left + Vector2(CELL - 0.08, 0.08), top_left + Vector2(0.08, CELL - 0.08)]
		painter.polygon(shine, colour.lightened(0.3), false)


## A padlock in a dark bubble on the badge's lower right.
static func _draw_lock_overlay(painter: BadgePainter) -> void:
	painter.dim = false
	var centre: Vector2 = OVERLAY_OFFSET
	var size: float = OVERLAY_RADIUS_RATIO
	painter.circle(centre, size, LOCK_BUBBLE_COLOUR, false)
	painter.arc(centre + Vector2(0.0, -0.05), size * 0.38, PI, TAU, Color.WHITE)
	var body: PackedVector2Array = [
		centre + Vector2(-0.5, -0.08) * size * 1.2, centre + Vector2(0.5, -0.08) * size * 1.2,
		centre + Vector2(0.5, 0.48) * size * 1.2, centre + Vector2(-0.5, 0.48) * size * 1.2]
	painter.polygon(body, Color.WHITE, false)


## A "!" in an amber bubble on the badge's lower right.
static func _draw_warning_overlay(painter: BadgePainter) -> void:
	var centre: Vector2 = OVERLAY_OFFSET
	var size: float = OVERLAY_RADIUS_RATIO
	painter.circle(centre, size, WARNING_RING_COLOUR, false)
	painter.circle(centre, size * 0.82, Color.WHITE, false)
	var bar: PackedVector2Array = [
		centre + Vector2(-0.1, -0.6) * size, centre + Vector2(0.1, -0.6) * size,
		centre + Vector2(0.07, 0.15) * size, centre + Vector2(-0.07, 0.15) * size]
	painter.polygon(bar, WARNING_MARK_COLOUR, false)
	painter.circle(centre + Vector2(0.0, 0.42) * size, size * 0.12, WARNING_MARK_COLOUR, false)


## Corners of a [param rect_size] rectangle centred on [param centre], turned by [param angle].
static func _rotated_rect(centre: Vector2, rect_size: Vector2, angle: float) -> PackedVector2Array:
	var half: Vector2 = rect_size / 2.0
	var points: PackedVector2Array = []
	for corner: Vector2 in [Vector2(-half.x, -half.y), Vector2(half.x, -half.y), Vector2(half.x, half.y), Vector2(-half.x, half.y)]:
		points.append(centre + corner.rotated(angle))
	return points


## Draws shapes given in badge units (centre = 0, 1 = [member scale]
## pixels) onto a canvas, greying colours out when [member dim] is set.
## Keeps the icon code above free of pixel maths.
class BadgePainter:
	extends RefCounted

	## Canvas being drawn on (inside its _draw).
	var canvas: CanvasItem
	## Pixel position of unit (0, 0).
	var origin: Vector2
	## Pixels per unit.
	var scale: float
	## Grey colours out (locked badges).
	var dim: bool

	func _init(target: CanvasItem, centre: Vector2, pixels_per_unit: float, greyed: bool) -> void:
		canvas = target
		origin = centre
		scale = pixels_per_unit
		dim = greyed

	## A filled circle, optionally outlined.
	func circle(centre: Vector2, radius: float, colour: Color, outlined: bool) -> void:
		canvas.draw_circle(_point(centre), radius * scale, _tone(colour), true, -1.0, true)
		if outlined:
			canvas.draw_circle(_point(centre), radius * scale, _tone(OUTLINE_COLOUR), false, _outline_width(), true)

	## A filled polygon, optionally outlined.
	func polygon(points: PackedVector2Array, colour: Color, outlined: bool) -> void:
		var pixels: PackedVector2Array = []
		for point: Vector2 in points:
			pixels.append(_point(point))
		canvas.draw_colored_polygon(pixels, _tone(colour))
		if outlined:
			pixels.append(pixels[0])
			canvas.draw_polyline(pixels, _tone(OUTLINE_COLOUR), _outline_width(), true)

	## A thick line (stems, planks).
	func line(from: Vector2, to: Vector2, colour: Color) -> void:
		canvas.draw_line(_point(from), _point(to), _tone(colour), _outline_width() * 1.2, true)

	## A thick arc (padlock shackle).
	func arc(centre: Vector2, radius: float, from_angle: float, to_angle: float, colour: Color) -> void:
		canvas.draw_arc(_point(centre), radius * scale, from_angle, to_angle, 12, _tone(colour), _outline_width() * 1.6, true)

	func _point(unit: Vector2) -> Vector2:
		return origin + unit * scale

	func _outline_width() -> float:
		return maxf(1.0, scale * OUTLINE_WIDTH_RATIO)

	func _tone(colour: Color) -> Color:
		if not dim:
			return colour
		var grey: float = colour.get_luminance()
		return colour.lerp(Color(grey, grey, grey, colour.a), LOCKED_GREY).lightened(LOCKED_LIGHTEN)
