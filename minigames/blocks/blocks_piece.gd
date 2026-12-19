## One building-material piece for "Foundation Fit" (no nodes).
##
## A piece is a fixed polyomino shape (1-5 cells) taken from
## [constant BlocksTuning.PIECE_LIBRARY] plus the material it is drawn in.
## Shapes are parsed once and cached, so dealing pieces is cheap.
class_name BlocksPiece
extends RefCounted

## Character that marks a block in a library pattern row.
const BLOCK_CHAR: String = "#"

## Index into [constant BlocksTuning.PIECE_LIBRARY].
var shape_index: int = 0

## Cells relative to the piece's top-left corner (smallest x and y are 0).
var cells: Array[Vector2i] = []

## Width and height of the piece's bounding box, in cells.
var extent: Vector2i = Vector2i.ONE

## Which building material it is drawn in (0 .. MATERIAL_COUNT - 1). Cosmetic.
var material: int = 0

## Parsed cells of every library shape, filled on first use.
static var _shape_cache: Array = []


## Creates the piece for library shape [param p_shape_index] in [param p_material].
func _init(p_shape_index: int = 0, p_material: int = 0) -> void:
	shape_index = p_shape_index
	material = p_material
	cells = shape_cells(p_shape_index)
	extent = extent_of(cells)


## Number of blocks in the piece.
func cell_count() -> int:
	return cells.size()


## Number of shapes in the library.
static func shape_count() -> int:
	return BlocksTuning.PIECE_LIBRARY.size()


## Cells of library shape [param index] (a fresh copy, safe to change).
static func shape_cells(index: int) -> Array[Vector2i]:
	if _shape_cache.is_empty():
		for entry: Dictionary in BlocksTuning.PIECE_LIBRARY:
			_shape_cache.append(parse_rows(entry["rows"]))
	var cached: Array[Vector2i] = _shape_cache[index]
	return cached.duplicate()


## Deal weight of library shape [param index].
static func shape_weight(index: int) -> int:
	return int(BlocksTuning.PIECE_LIBRARY[index]["weight"])


## Turns text rows like ["##", "#."] into cell offsets (x = column, y = row).
static func parse_rows(rows: Array) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for y: int in rows.size():
		var row: String = String(rows[y])
		for x: int in row.length():
			if row[x] == BLOCK_CHAR:
				result.append(Vector2i(x, y))
	return result


## Size of the bounding box of [param shape_cells_list].
static func extent_of(shape_cells_list: Array[Vector2i]) -> Vector2i:
	var largest: Vector2i = Vector2i.ZERO
	for cell: Vector2i in shape_cells_list:
		largest = Vector2i(maxi(largest.x, cell.x), maxi(largest.y, cell.y))
	return largest + Vector2i.ONE
