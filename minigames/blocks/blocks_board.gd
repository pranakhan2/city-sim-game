## The foundation grid of "Foundation Fit" and its rules (no nodes).
##
## Each cell is empty or holds a block of some material. A piece fits when
## all its cells land on empty cells inside the grid. After a placement,
## every completely filled row and column is cleared at the same time (a
## cell where a full row and a full column cross is cleared once).
## Blueprint marks are special cells: clearing a line through a covered
## blueprint pays a bonus and uses the mark up.
##
## Tested headlessly in tests/test_blocks.gd.
class_name BlocksBoard
extends RefCounted

## Value of a cell with no block on it.
const EMPTY: int = -1


## What one placement did, for scoring and animation.
class PlaceResult:
	extends RefCounted
	## Cells the piece now covers (absolute grid cells).
	var placed_cells: Array[Vector2i] = []
	## Indices of rows that were completed and cleared (top = 0).
	var cleared_rows: Array[int] = []
	## Indices of columns that were completed and cleared (left = 0).
	var cleared_columns: Array[int] = []
	## Every cleared cell once: {"cell": Vector2i, "material": int}.
	var cleared_cells: Array[Dictionary] = []
	## Blueprint cells that were cleared (and so pay their bonus).
	var cleared_blueprints: Array[Vector2i] = []

	## Rows plus columns cleared.
	func line_count() -> int:
		return cleared_rows.size() + cleared_columns.size()


## Columns of the grid.
var width: int = BlocksTuning.BOARD_WIDTH

## Rows of the grid.
var height: int = BlocksTuning.BOARD_HEIGHT

## Blueprint marks currently on the board: cell -> true. They stay put
## when a block covers them and disappear when their cell is cleared.
var blueprints: Dictionary = {}

## Material index per cell (row-major), or [constant EMPTY].
var _cells: PackedInt32Array = []


## Creates an empty board of [param p_width] x [param p_height] cells.
func _init(p_width: int = BlocksTuning.BOARD_WIDTH, p_height: int = BlocksTuning.BOARD_HEIGHT) -> void:
	width = p_width
	height = p_height
	_cells.resize(width * height)
	_cells.fill(EMPTY)


# --- Queries ---------------------------------------------------------------------

## True if [param cell] lies on the grid.
func is_inside(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < width and cell.y < height


## Material at [param cell], or [constant EMPTY] (also for cells off the grid).
func get_cell(cell: Vector2i) -> int:
	if not is_inside(cell):
		return EMPTY
	return _cells[_index(cell)]


## True if [param cell] is on the grid and has no block.
func is_empty(cell: Vector2i) -> bool:
	return is_inside(cell) and _cells[_index(cell)] == EMPTY


## True if [param piece] fits with its top-left corner on [param origin].
func can_place(piece: BlocksPiece, origin: Vector2i) -> bool:
	for offset: Vector2i in piece.cells:
		if not is_empty(origin + offset):
			return false
	return true


## True if [param piece] fits anywhere on the board.
func fits_anywhere(piece: BlocksPiece) -> bool:
	return not find_fit(piece).is_empty()


## Every origin where [param piece] fits (row by row).
func find_fits(piece: BlocksPiece) -> Array[Vector2i]:
	var fits: Array[Vector2i] = []
	for y: int in height - piece.extent.y + 1:
		for x: int in width - piece.extent.x + 1:
			if can_place(piece, Vector2i(x, y)):
				fits.append(Vector2i(x, y))
	return fits


## The first origin where [param piece] fits, or an empty array if none.
## Returned as an array so "no fit" cannot be mistaken for cell (0, 0).
func find_fit(piece: BlocksPiece) -> Array[Vector2i]:
	for y: int in height - piece.extent.y + 1:
		for x: int in width - piece.extent.x + 1:
			if can_place(piece, Vector2i(x, y)):
				return [Vector2i(x, y)]
	return []


## Rows and columns that [param piece] at [param origin] would complete,
## without changing the board: {"rows": Array[int], "columns": Array[int]}.
## Used by the ghost preview. Assumes the placement is legal.
func preview_clears(piece: BlocksPiece, origin: Vector2i) -> Dictionary:
	var added: Dictionary = {}
	for offset: Vector2i in piece.cells:
		added[origin + offset] = true
	return {"rows": _full_rows(added), "columns": _full_columns(added)}


## Number of cells that hold a block.
func filled_count() -> int:
	var count: int = 0
	for value: int in _cells:
		if value != EMPTY:
			count += 1
	return count


## Empty cells that could take a new blueprint mark: not already marked and
## at least [constant BlocksTuning.BLUEPRINT_EDGE_MARGIN] cells from the edge.
func blueprint_candidates() -> Array[Vector2i]:
	var margin: int = BlocksTuning.BLUEPRINT_EDGE_MARGIN
	var candidates: Array[Vector2i] = []
	for y: int in range(margin, height - margin):
		for x: int in range(margin, width - margin):
			var cell: Vector2i = Vector2i(x, y)
			if is_empty(cell) and not blueprints.has(cell):
				candidates.append(cell)
	return candidates


# --- Changes ---------------------------------------------------------------------

## Lays [param piece] at [param origin] and clears any completed lines.
## Returns null (and changes nothing) if the piece does not fit.
func place(piece: BlocksPiece, origin: Vector2i) -> PlaceResult:
	if not can_place(piece, origin):
		return null
	var result: PlaceResult = PlaceResult.new()
	for offset: Vector2i in piece.cells:
		var cell: Vector2i = origin + offset
		_cells[_index(cell)] = piece.material
		result.placed_cells.append(cell)
	result.cleared_rows = _full_rows({})
	result.cleared_columns = _full_columns({})
	_clear_lines(result)
	return result


## Puts [param material] on [param cell] directly (tests and debugging).
func set_cell(cell: Vector2i, material: int) -> void:
	if is_inside(cell):
		_cells[_index(cell)] = material


## Adds blueprint marks on random candidate cells until there are
## [param target_count]; returns the new marks. Uses [param rng] so a seeded
## round is repeatable.
func top_up_blueprints(target_count: int, rng: RandomNumberGenerator) -> Array[Vector2i]:
	var added: Array[Vector2i] = []
	var candidates: Array[Vector2i] = blueprint_candidates()
	while blueprints.size() < target_count and not candidates.is_empty():
		var cell: Vector2i = candidates.pop_at(rng.randi_range(0, candidates.size() - 1))
		blueprints[cell] = true
		added.append(cell)
	return added


# --- Internals -------------------------------------------------------------------

func _index(cell: Vector2i) -> int:
	return cell.y * width + cell.x


## A cell counts as filled if it holds a block or is in [param extra]
## (cells a previewed piece would cover).
func _is_filled_with(cell: Vector2i, extra: Dictionary) -> bool:
	return _cells[_index(cell)] != EMPTY or extra.has(cell)


func _full_rows(extra: Dictionary) -> Array[int]:
	var rows: Array[int] = []
	for y: int in height:
		var full: bool = true
		for x: int in width:
			if not _is_filled_with(Vector2i(x, y), extra):
				full = false
				break
		if full:
			rows.append(y)
	return rows


func _full_columns(extra: Dictionary) -> Array[int]:
	var columns: Array[int] = []
	for x: int in width:
		var full: bool = true
		for y: int in height:
			if not _is_filled_with(Vector2i(x, y), extra):
				full = false
				break
		if full:
			columns.append(x)
	return columns


func _clear_lines(result: PlaceResult) -> void:
	var to_clear: Dictionary = {}
	for y: int in result.cleared_rows:
		for x: int in width:
			to_clear[Vector2i(x, y)] = true
	for x: int in result.cleared_columns:
		for y: int in height:
			to_clear[Vector2i(x, y)] = true
	for cell: Vector2i in to_clear:
		result.cleared_cells.append({"cell": cell, "material": _cells[_index(cell)]})
		_cells[_index(cell)] = EMPTY
		if blueprints.has(cell):
			blueprints.erase(cell)
			result.cleared_blueprints.append(cell)
