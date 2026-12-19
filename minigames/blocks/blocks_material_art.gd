## Procedural drawing of the building-material blocks in "Foundation Fit".
##
## Every material has its own colour AND its own surface pattern (brick
## courses, wood grain, glazed tiles, cobbles, glass shine, roof slates), so
## pieces stay easy to tell apart for colour-blind players too. Shared by the
## board, the tray and the dragged piece; drawing goes onto any CanvasItem
## from its _draw(), so no image assets are needed.
## Swap this class for textured sprites when real art arrives.
class_name BlocksMaterialArt
extends RefCounted

## Material ids (indices into [constant BASE_COLOURS]).
enum MaterialId { BRICK, TIMBER, TILE, STONE, GLASS, SLATE }

## Display names, in [enum MaterialId] order (used for debugging and future tooltips).
const NAMES: Array[String] = ["Brick", "Timber", "Tile", "Stone", "Glass", "Slate"]

## Main colour of each material, in [enum MaterialId] order.
const BASE_COLOURS: Array[Color] = [
	Color(0.78, 0.33, 0.24),  # brick: terracotta red
	Color(0.80, 0.60, 0.33),  # timber: warm pine
	Color(0.18, 0.62, 0.56),  # tile: glazed teal
	Color(0.56, 0.58, 0.61),  # stone: granite grey
	Color(0.55, 0.82, 0.96),  # glass: sky blue
	Color(0.44, 0.36, 0.62),  # slate: plum slate
]

## Colour of a tray piece that no longer fits anywhere.
const UNUSABLE_COLOUR: Color = Color(0.62, 0.6, 0.58)

## Gap between neighbouring blocks, relative to the cell size.
const BLOCK_INSET_RATIO: float = 0.04

## Width of the light bevel (top/left) and shadow (bottom/right), relative to the cell.
const BEVEL_RATIO: float = 0.08

## How much lighter the bevel highlight is than the base colour.
const BEVEL_LIGHTEN: float = 0.3

## How much darker the bevel shadow and pattern lines are.
const SHADOW_DARKEN: float = 0.3

## Width of pattern lines (mortar, grain, grout), relative to the cell.
const PATTERN_LINE_RATIO: float = 0.05

## Points along each wavy timber grain line.
const GRAIN_SEGMENTS: int = 10

## Wave height of timber grain, relative to the cell.
const GRAIN_WAVE_RATIO: float = 0.04

## Segments used for round shapes (cobbles, slate scallops, knots).
const ROUND_SEGMENTS: int = 16

## Opacity of the glass shine streaks.
const GLASS_SHINE_ALPHA: float = 0.7

## Cobble layout for stone: centre (0..1 of the inner square) and radius (of the cell).
const COBBLES: Array[Vector3] = [
	Vector3(0.3, 0.3, 0.2),
	Vector3(0.72, 0.28, 0.17),
	Vector3(0.28, 0.74, 0.17),
	Vector3(0.7, 0.7, 0.21),
]


## Draws one block of [param material] filling [param rect] on [param canvas].
## [param usable] false draws the greyed "does not fit" look;
## [param alpha] fades the whole block (ghost previews, vanishing blocks).
static func draw_block(canvas: CanvasItem, rect: Rect2, material: int, usable: bool = true, alpha: float = 1.0) -> void:
	var cell: float = minf(rect.size.x, rect.size.y)
	var block: Rect2 = rect.grow(-cell * BLOCK_INSET_RATIO)
	var base: Color = BASE_COLOURS[material] if usable else UNUSABLE_COLOUR
	base.a = alpha
	canvas.draw_rect(block, base)
	_draw_bevel(canvas, block, base, cell)
	var inner: Rect2 = block.grow(-cell * BEVEL_RATIO)
	var line_colour: Color = base.darkened(SHADOW_DARKEN)
	var line_width: float = maxf(1.0, cell * PATTERN_LINE_RATIO)
	match material:
		MaterialId.BRICK:
			_draw_brick(canvas, inner, line_colour, line_width)
		MaterialId.TIMBER:
			_draw_timber(canvas, inner, line_colour, line_width, cell)
		MaterialId.TILE:
			_draw_tile(canvas, inner, base, line_colour, line_width)
		MaterialId.STONE:
			_draw_stone(canvas, inner, base, line_colour, cell)
		MaterialId.GLASS:
			_draw_glass(canvas, inner, line_colour, line_width, alpha)
		MaterialId.SLATE:
			_draw_slate(canvas, inner, line_colour, line_width)


## Light top/left edge and dark bottom/right edge so blocks read as raised.
static func _draw_bevel(canvas: CanvasItem, block: Rect2, base: Color, cell: float) -> void:
	var bevel: float = cell * BEVEL_RATIO
	var light: Color = base.lightened(BEVEL_LIGHTEN)
	var dark: Color = base.darkened(SHADOW_DARKEN)
	var top_left: Vector2 = block.position
	var top_right: Vector2 = Vector2(block.end.x, block.position.y)
	var bottom_left: Vector2 = Vector2(block.position.x, block.end.y)
	var bottom_right: Vector2 = block.end
	var inset: Vector2 = Vector2.ONE * bevel
	canvas.draw_colored_polygon(PackedVector2Array([top_left, top_right, top_right + Vector2(-bevel, bevel), top_left + inset, bottom_left + Vector2(bevel, -bevel), bottom_left]), light)
	canvas.draw_colored_polygon(PackedVector2Array([bottom_right, bottom_left, bottom_left + Vector2(bevel, -bevel), bottom_right - inset, top_right + Vector2(-bevel, bevel), top_right]), dark)


## Two courses of bricks with staggered joints.
static func _draw_brick(canvas: CanvasItem, inner: Rect2, colour: Color, width: float) -> void:
	var middle_y: float = inner.get_center().y
	canvas.draw_line(Vector2(inner.position.x, middle_y), Vector2(inner.end.x, middle_y), colour, width)
	var top_joint_x: float = inner.position.x + inner.size.x * 0.5
	canvas.draw_line(Vector2(top_joint_x, inner.position.y), Vector2(top_joint_x, middle_y), colour, width)
	for fraction: float in [0.25, 0.75]:
		var joint_x: float = inner.position.x + inner.size.x * fraction
		canvas.draw_line(Vector2(joint_x, middle_y), Vector2(joint_x, inner.end.y), colour, width)


## Three wavy grain lines and a knot.
static func _draw_timber(canvas: CanvasItem, inner: Rect2, colour: Color, width: float, cell: float) -> void:
	var wave: float = cell * GRAIN_WAVE_RATIO
	for fraction: float in [0.22, 0.5, 0.78]:
		var points: PackedVector2Array = []
		for step: int in GRAIN_SEGMENTS + 1:
			var t: float = float(step) / float(GRAIN_SEGMENTS)
			var y: float = inner.position.y + inner.size.y * fraction + sin(t * TAU + fraction * TAU) * wave
			points.append(Vector2(inner.position.x + inner.size.x * t, y))
		canvas.draw_polyline(points, colour, width * 0.7)
	var knot_centre: Vector2 = inner.position + inner.size * Vector2(0.68, 0.36)
	canvas.draw_arc(knot_centre, cell * 0.07, 0.0, TAU, ROUND_SEGMENTS, colour, width * 0.7)


## A 2x2 grid of small glazed tiles, each with a glint.
static func _draw_tile(canvas: CanvasItem, inner: Rect2, base: Color, colour: Color, width: float) -> void:
	var centre: Vector2 = inner.get_center()
	canvas.draw_line(Vector2(inner.position.x, centre.y), Vector2(inner.end.x, centre.y), colour, width)
	canvas.draw_line(Vector2(centre.x, inner.position.y), Vector2(centre.x, inner.end.y), colour, width)
	var glint: Color = base.lightened(0.55)
	var quarter: Vector2 = inner.size / 2.0
	for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
		var tile_origin: Vector2 = inner.position + quarter * corner
		canvas.draw_rect(Rect2(tile_origin + quarter * 0.18, quarter * Vector2(0.3, 0.14)), glint)


## Round cobbles on darker grout.
static func _draw_stone(canvas: CanvasItem, inner: Rect2, base: Color, colour: Color, cell: float) -> void:
	canvas.draw_rect(inner, colour.lerp(base, 0.4))
	var cobble: Color = base.lightened(0.12)
	for spec: Vector3 in COBBLES:
		var centre: Vector2 = inner.position + inner.size * Vector2(spec.x, spec.y)
		canvas.draw_circle(centre, cell * spec.z, cobble)


## A window frame with two diagonal shine streaks.
static func _draw_glass(canvas: CanvasItem, inner: Rect2, colour: Color, width: float, alpha: float) -> void:
	canvas.draw_rect(inner, colour, false, width)
	var shine: Color = Color(1.0, 1.0, 1.0, GLASS_SHINE_ALPHA * alpha)
	var size: Vector2 = inner.size
	var origin: Vector2 = inner.position
	canvas.draw_line(origin + size * Vector2(0.15, 0.55), origin + size * Vector2(0.55, 0.15), shine, width * 1.6)
	canvas.draw_line(origin + size * Vector2(0.35, 0.8), origin + size * Vector2(0.8, 0.35), shine, width)


## Two rows of overlapping scalloped roof slates.
static func _draw_slate(canvas: CanvasItem, inner: Rect2, colour: Color, width: float) -> void:
	var scallops: int = 3
	var radius: float = inner.size.x / float(scallops) / 2.0
	for row: int in 2:
		var y: float = inner.position.y + inner.size.y * (0.35 + 0.5 * float(row)) - radius
		var shift: float = radius if row == 1 else 0.0
		for i: int in scallops:
			var x: float = inner.position.x + radius + float(i) * radius * 2.0 + shift
			if x + radius > inner.end.x + 0.5:
				continue  # the shifted row would overhang the block
			canvas.draw_arc(Vector2(x, y), radius, 0.0, PI, ROUND_SEGMENTS, colour, width)
