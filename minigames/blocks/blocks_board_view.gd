## Draws the "Foundation Fit" foundation grid, the ghost preview and the
## clear animations.
##
## The board is a square of cells centred in this Control and scaled to fit,
## so it works in landscape and portrait. It has no input of its own: the
## game (blocks.gd) tells it where the dragged piece would land with
## [method show_ghost], and calls [method play_placement] after a placement
## so the board can flash, sweep the cleared lines and pop up the points.
class_name BlocksBoardView
extends Control

## Concrete slab colour of an empty cell.
const SLAB_COLOUR: Color = Color(0.82, 0.8, 0.76)

## Slightly darker slab for every other cell, so cells are easy to count.
const SLAB_ALT_COLOUR: Color = Color(0.78, 0.76, 0.72)

## Groove between slab cells.
const GROOVE_COLOUR: Color = Color(0.66, 0.63, 0.58)

## Groove width relative to the cell size.
const GROOVE_RATIO: float = 0.03

## Timber formwork frame around the foundation.
const FRAME_COLOUR: Color = Color(0.62, 0.43, 0.24)

## Darker edge of the frame planks.
const FRAME_EDGE_COLOUR: Color = Color(0.45, 0.3, 0.16)

## Frame width relative to the cell size.
const FRAME_RATIO: float = 0.32

## Blueprint paper colour (marks on empty cells).
const BLUEPRINT_COLOUR: Color = Color(0.2, 0.42, 0.8)

## White lines drawn on blueprint paper.
const BLUEPRINT_INK_COLOUR: Color = Color(0.92, 0.96, 1.0)

## Size of the blueprint badge on a covered cell, relative to the cell.
const BLUEPRINT_BADGE_RATIO: float = 0.34

## Gap between the badge and the block's corner, relative to the cell.
const BLUEPRINT_BADGE_GAP_RATIO: float = 0.1

## Blueprint sheet size on an empty cell, relative to the cell.
const BLUEPRINT_SHEET_RATIO: float = 0.8

## Inset of the sheet's white border, relative to the sheet.
const BLUEPRINT_BORDER_INSET_RATIO: float = 0.08

## Width of blueprint ink lines, relative to the cell.
const BLUEPRINT_INK_RATIO: float = 0.03

## Half-size of the house glyph, relative to the sheet or badge.
const BLUEPRINT_GLYPH_RATIO: float = 0.3

## Where the roof meets the walls, as a share of the glyph's half-size above its centre.
const HOUSE_EAVES_RATIO: float = 0.1

## Opacity of the ghost preview blocks.
const GHOST_ALPHA: float = 0.55

## Highlight laid over lines the ghost would clear.
const CLEAR_HINT_COLOUR: Color = Color(1.0, 0.9, 0.35, 0.45)

## Outline of the ghost piece.
const GHOST_OUTLINE_COLOUR: Color = Color(1.0, 1.0, 1.0, 0.9)

## Width of the ghost outline relative to the cell.
const GHOST_OUTLINE_RATIO: float = 0.05

## Score popup colours and sizes (pixels per cell-size unit are applied).
const POPUP_COLOUR: Color = Color(1.0, 1.0, 1.0)
const POPUP_OUTLINE_COLOUR: Color = Color(0.35, 0.2, 0.08)
const POPUP_FONT_RATIO: float = 0.55
const POPUP_OUTLINE_SIZE: int = 10
## Width of the popup text box, in cells (wide enough for "Blueprint +900").
const POPUP_WIDTH_CELLS: float = 5.0

## Banner (combo, multi-line, round end) colours and size.
const BANNER_COLOUR: Color = Color(1.0, 0.84, 0.3)
const BANNER_FONT_RATIO: float = 0.85

## Blueprint bonus popup colour.
const BLUEPRINT_POPUP_COLOUR: Color = Color(0.7, 0.85, 1.0)

# --- Animation timings (seconds) ---------------------------------------------

## Delay between neighbouring cells vanishing along a cleared line (the sweep).
const VANISH_STAGGER: float = 0.03
## Score popups rise this far (in cells) over this long.
const POPUP_RISE_CELLS: float = 0.9
const POPUP_TIME: float = 0.9
## Banner timings.
const BANNER_IN_TIME: float = 0.18
const BANNER_HOLD_TIME: float = 0.6
const BANNER_OUT_TIME: float = 0.25
## Newly drawn blueprint marks grow in over this long.
const BLUEPRINT_APPEAR_TIME: float = 0.35

## Words for clearing several lines at once (index = lines - 2).
const MULTI_LINE_WORDS: Array[String] = ["Double!", "Triple!", "Quadruple!", "Mega clear!"]

var _board: BlocksBoard
var _cell_pixels: float = 1.0
var _board_origin: Vector2 = Vector2.ZERO
var _ghost_piece: BlocksPiece = null
var _ghost_origin: Vector2i = Vector2i.ZERO
var _ghost_rows: Array[int] = []
var _ghost_columns: Array[int] = []
var _effects: Node2D
## Blueprint cell -> 0..1 grow-in progress for marks that just appeared.
var _blueprint_growth: Dictionary = {}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_effects = Node2D.new()
	add_child(_effects)
	resized.connect(_on_resized)


# --- Public API ------------------------------------------------------------------

## Shows [param board] (call again after a new round starts).
func set_board(board: BlocksBoard) -> void:
	_board = board
	clear_ghost()
	_blueprint_growth.clear()
	for child: Node in _effects.get_children():
		child.queue_free()
	_on_resized()


## Size of one cell in this view's local pixels.
func get_cell_pixels() -> float:
	return _cell_pixels


## Cell size in global (canvas) pixels, for sizing the dragged piece.
func get_global_cell_pixels() -> float:
	return _cell_pixels * get_global_transform().get_scale().x


## The grid cell nearest to a piece whose top-left corner is at
## [param global_top_left] (snapping the dragged piece to the grid).
## May lie off the board; check with [method BlocksBoard.can_place].
func nearest_origin(global_top_left: Vector2) -> Vector2i:
	var local: Vector2 = get_global_transform().affine_inverse() * global_top_left
	var in_cells: Vector2 = (local - _board_origin) / _cell_pixels
	return Vector2i(roundi(in_cells.x), roundi(in_cells.y))


## Global position of the top-left corner of [param cell].
func cell_to_global(cell: Vector2i) -> Vector2:
	return get_global_transform() * _cell_rect(cell).position


## Shows [param piece] as a see-through ghost at [param origin] and
## highlights the [param rows] and [param columns] it would clear.
func show_ghost(piece: BlocksPiece, origin: Vector2i, rows: Array[int], columns: Array[int]) -> void:
	_ghost_piece = piece
	_ghost_origin = origin
	_ghost_rows = rows
	_ghost_columns = columns
	queue_redraw()


## Hides the ghost preview.
func clear_ghost() -> void:
	if _ghost_piece == null:
		return
	_ghost_piece = null
	_ghost_rows = []
	_ghost_columns = []
	queue_redraw()


## Plays everything a placement did: a flash on the new blocks, a sweep and
## popping blocks along each cleared line, the points popup, multi-line and
## combo banners, and new blueprint marks growing in. Does not block.
func play_placement(result: BlocksBoard.PlaceResult, placement_score: BlocksRound.PlacementScore, new_blueprints: Array[Vector2i]) -> void:
	clear_ghost()
	for cell: Vector2i in result.placed_cells:
		_effects.add_child(BlocksEffect.make_flash(_cell_rect(cell)))
	_play_line_clears(result)
	_show_points(result, placement_score)
	for cell: Vector2i in new_blueprints:
		_grow_blueprint(cell)
	queue_redraw()


## Shows a big centred message that pops in, holds and fades. Does not block.
func show_banner(text: String) -> void:
	var font_size: int = int(_cell_pixels * BANNER_FONT_RATIO)
	var banner: Label = _make_outlined_label(text, font_size, BANNER_COLOUR)
	var board_size: Vector2 = _board_pixel_size()
	banner.size = Vector2(board_size.x, font_size * 2.0)
	banner.position = _board_origin + Vector2(0.0, board_size.y / 2.0 - banner.size.y / 2.0)
	banner.pivot_offset = banner.size / 2.0
	banner.scale = Vector2.ZERO
	_effects.add_child(banner)
	var tween: Tween = banner.create_tween()
	tween.tween_property(banner, "scale", Vector2.ONE, BANNER_IN_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(BANNER_HOLD_TIME)
	tween.tween_property(banner, "modulate:a", 0.0, BANNER_OUT_TIME)
	tween.tween_callback(banner.queue_free)


# --- Drawing -----------------------------------------------------------------------

func _draw() -> void:
	if _board == null:
		return
	_draw_frame()
	for y: int in _board.height:
		for x: int in _board.width:
			_draw_cell(Vector2i(x, y))
	_draw_ghost()


func _draw_frame() -> void:
	var frame_width: float = _cell_pixels * FRAME_RATIO
	var board_rect: Rect2 = Rect2(_board_origin, _board_pixel_size())
	var outer: Rect2 = board_rect.grow(frame_width)
	draw_rect(outer, FRAME_EDGE_COLOUR)
	draw_rect(outer.grow(-frame_width * 0.15), FRAME_COLOUR)
	draw_rect(board_rect.grow(frame_width * 0.1), FRAME_EDGE_COLOUR)
	draw_rect(board_rect, GROOVE_COLOUR)


func _draw_cell(cell: Vector2i) -> void:
	var rect: Rect2 = _cell_rect(cell)
	var material: int = _board.get_cell(cell)
	if material == BlocksBoard.EMPTY:
		var slab: Color = SLAB_COLOUR if (cell.x + cell.y) % 2 == 0 else SLAB_ALT_COLOUR
		draw_rect(rect.grow(-_cell_pixels * GROOVE_RATIO), slab)
		if _board.blueprints.has(cell):
			_draw_blueprint_mark(rect, float(_blueprint_growth.get(cell, 1.0)))
	else:
		BlocksMaterialArt.draw_block(self, rect, material)
		if _board.blueprints.has(cell):
			_draw_blueprint_badge(rect)


## A sheet of blueprint paper with a little house drawn on it.
func _draw_blueprint_mark(rect: Rect2, growth: float) -> void:
	if growth <= 0.0:
		return
	var sheet_size: Vector2 = rect.size * BLUEPRINT_SHEET_RATIO * growth
	var sheet: Rect2 = Rect2(rect.get_center() - sheet_size / 2.0, sheet_size)
	draw_rect(sheet, BLUEPRINT_COLOUR)
	var ink_width: float = maxf(1.0, _cell_pixels * BLUEPRINT_INK_RATIO)
	draw_rect(sheet.grow(-sheet.size.x * BLUEPRINT_BORDER_INSET_RATIO), BLUEPRINT_INK_COLOUR, false, ink_width)
	_draw_house_glyph(sheet.get_center(), sheet.size.x * BLUEPRINT_GLYPH_RATIO, ink_width)


## A small blueprint corner badge on a block that covers a blueprint.
func _draw_blueprint_badge(rect: Rect2) -> void:
	var badge_size: float = _cell_pixels * BLUEPRINT_BADGE_RATIO
	var corner_gap: float = _cell_pixels * BLUEPRINT_BADGE_GAP_RATIO
	var badge: Rect2 = Rect2(rect.end - Vector2.ONE * (badge_size + corner_gap), Vector2.ONE * badge_size)
	draw_rect(badge, BLUEPRINT_COLOUR)
	var ink_width: float = maxf(1.0, _cell_pixels * BLUEPRINT_INK_RATIO)
	draw_rect(badge, BLUEPRINT_INK_COLOUR, false, ink_width)
	_draw_house_glyph(badge.get_center(), badge_size * BLUEPRINT_GLYPH_RATIO, ink_width)


## Outline of a house (walls and roof) centred on [param centre].
func _draw_house_glyph(centre: Vector2, half_size: float, width: float) -> void:
	var wall_top: float = centre.y - half_size * HOUSE_EAVES_RATIO
	var points: PackedVector2Array = [
		Vector2(centre.x - half_size, centre.y + half_size),
		Vector2(centre.x - half_size, wall_top),
		Vector2(centre.x, centre.y - half_size),
		Vector2(centre.x + half_size, wall_top),
		Vector2(centre.x + half_size, centre.y + half_size),
		Vector2(centre.x - half_size, centre.y + half_size),
	]
	draw_polyline(points, BLUEPRINT_INK_COLOUR, width)


func _draw_ghost() -> void:
	if _ghost_piece == null:
		return
	for row: int in _ghost_rows:
		draw_rect(Rect2(_cell_rect(Vector2i(0, row)).position, Vector2(_board_pixel_size().x, _cell_pixels)), CLEAR_HINT_COLOUR)
	for column: int in _ghost_columns:
		draw_rect(Rect2(_cell_rect(Vector2i(column, 0)).position, Vector2(_cell_pixels, _board_pixel_size().y)), CLEAR_HINT_COLOUR)
	var top_left: Vector2 = _cell_rect(_ghost_origin).position
	BlocksPieceSprite.draw_piece(self, _ghost_piece, top_left, _cell_pixels, true, GHOST_ALPHA)
	var outline_width: float = maxf(1.0, _cell_pixels * GHOST_OUTLINE_RATIO)
	for offset: Vector2i in _ghost_piece.cells:
		draw_rect(_cell_rect(_ghost_origin + offset).grow(-outline_width), GHOST_OUTLINE_COLOUR, false, outline_width)


# --- Effects -----------------------------------------------------------------------

func _play_line_clears(result: BlocksBoard.PlaceResult) -> void:
	var board_size: Vector2 = _board_pixel_size()
	for row: int in result.cleared_rows:
		var line_rect: Rect2 = Rect2(_cell_rect(Vector2i(0, row)).position, Vector2(board_size.x, _cell_pixels))
		_effects.add_child(BlocksEffect.make_sweep(line_rect, true))
	for column: int in result.cleared_columns:
		var line_rect: Rect2 = Rect2(_cell_rect(Vector2i(column, 0)).position, Vector2(_cell_pixels, board_size.y))
		_effects.add_child(BlocksEffect.make_sweep(line_rect, false))
	for record: Dictionary in result.cleared_cells:
		var cell: Vector2i = record["cell"]
		# Stagger outward from the placed piece so the clear "runs" along the line.
		var delay: float = _distance_to_piece(cell, result.placed_cells) * VANISH_STAGGER
		_effects.add_child(BlocksEffect.make_vanish(_cell_rect(cell), int(record["material"]), delay))


func _distance_to_piece(cell: Vector2i, piece_cells: Array[Vector2i]) -> float:
	var nearest: int = maxi(_board.width, _board.height)
	for piece_cell: Vector2i in piece_cells:
		nearest = mini(nearest, absi(cell.x - piece_cell.x) + absi(cell.y - piece_cell.y))
	return float(nearest)


func _show_points(result: BlocksBoard.PlaceResult, placement_score: BlocksRound.PlacementScore) -> void:
	var centre: Vector2 = Vector2.ZERO
	var source_cells: Array[Vector2i] = result.placed_cells
	for cell: Vector2i in source_cells:
		centre += _cell_rect(cell).get_center()
	centre /= float(source_cells.size())
	_spawn_popup("+%d" % placement_score.total(), centre, POPUP_COLOUR, 0.0)
	if not result.cleared_blueprints.is_empty():
		var bonus_text: String = "Blueprint +%d" % placement_score.blueprint_points
		_spawn_popup(bonus_text, centre + Vector2(0.0, _cell_pixels * 0.8), BLUEPRINT_POPUP_COLOUR, 0.15)
	var banner_text: String = ""
	if placement_score.lines >= 2:
		banner_text = MULTI_LINE_WORDS[mini(placement_score.lines - 2, MULTI_LINE_WORDS.size() - 1)]
	if placement_score.multiplier_percent > 100:
		var combo_text: String = "Combo x%s" % _format_multiplier(placement_score.multiplier_percent)
		banner_text = combo_text if banner_text.is_empty() else banner_text + "\n" + combo_text
	if not banner_text.is_empty():
		show_banner(banner_text)


## "1.5" for 150 %, "2" for 200 %.
static func _format_multiplier(percent: int) -> String:
	if percent % 100 == 0:
		return str(percent / 100)
	return "%.1f" % (float(percent) / 100.0)


func _spawn_popup(text: String, centre: Vector2, colour: Color, delay: float) -> void:
	var font_size: int = int(_cell_pixels * POPUP_FONT_RATIO)
	var popup: Label = _make_outlined_label(text, font_size, colour)
	popup.size = Vector2(_cell_pixels * POPUP_WIDTH_CELLS, font_size * 1.5)
	# Keep the text over the board so it never spills onto the HUD or tray.
	var board_rect: Rect2 = Rect2(_board_origin, _board_pixel_size())
	var half_width: float = minf(popup.size.x, board_rect.size.x) / 2.0
	centre.x = clampf(centre.x, board_rect.position.x + half_width, board_rect.end.x - half_width)
	popup.position = centre - popup.size / 2.0
	popup.modulate.a = 0.0 if delay > 0.0 else 1.0
	_effects.add_child(popup)
	var tween: Tween = popup.create_tween()
	tween.tween_interval(delay)
	tween.tween_property(popup, "modulate:a", 1.0, 0.0)
	tween.set_parallel(true)
	tween.tween_property(popup, "position:y", popup.position.y - _cell_pixels * POPUP_RISE_CELLS, POPUP_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(popup, "modulate:a", 0.0, POPUP_TIME * 0.4).set_delay(POPUP_TIME * 0.6)
	tween.chain().tween_callback(popup.queue_free)


func _grow_blueprint(cell: Vector2i) -> void:
	_blueprint_growth[cell] = 0.0
	var tween: Tween = create_tween()
	tween.tween_method(func(value: float) -> void:
		_blueprint_growth[cell] = value
		queue_redraw(), 0.0, 1.0, BLUEPRINT_APPEAR_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func() -> void: _blueprint_growth.erase(cell))


func _make_outlined_label(text: String, font_size: int, colour: Color) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", colour)
	label.add_theme_color_override("font_outline_color", POPUP_OUTLINE_COLOUR)
	label.add_theme_constant_override("outline_size", POPUP_OUTLINE_SIZE)
	return label


# --- Layout ------------------------------------------------------------------------

func _on_resized() -> void:
	if _board == null:
		return
	# Cells stay square; the frame needs FRAME_RATIO of a cell on every side.
	var cells_needed: Vector2 = Vector2(_board.width, _board.height) + Vector2.ONE * FRAME_RATIO * 2.0
	_cell_pixels = maxf(1.0, minf(size.x / cells_needed.x, size.y / cells_needed.y))
	_board_origin = (size - _board_pixel_size()) / 2.0
	queue_redraw()


func _board_pixel_size() -> Vector2:
	return Vector2(_board.width, _board.height) * _cell_pixels


func _cell_rect(cell: Vector2i) -> Rect2:
	return Rect2(_board_origin + Vector2(cell) * _cell_pixels, Vector2.ONE * _cell_pixels)
