## The Tinker Bench workbench grid and its rules (no nodes, smoke-tested in
## tests/test_merge.gd).
##
## Each cell holds an item tier (1 = nail ... [constant MergeTuning.MAX_TIER])
## or [constant EMPTY]. Two items of the same tier can be merged from any
## cell onto any other - position only matters for keeping the bench tidy -
## which makes the next tier in the target cell and frees the source cell.
## The bench fills up as the supply crate hands out parts, so free space is
## the pressure: merge to make room.
class_name MergeBoard
extends RefCounted

## Value of a cell with no item in it.
const EMPTY: int = 0

## Returned by cell searches that find nothing.
const NO_CELL: Vector2i = Vector2i(-1, -1)

## Columns.
var width: int

## Rows.
var height: int

## Tier per cell, row-major (index = y * width + x).
var _tiers: PackedInt32Array = PackedInt32Array()
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


## Makes an empty [param board_width] x [param board_height] bench. A
## [param seed_value] other than 0 makes spawns repeatable (tests, simulation).
func _init(board_width: int = MergeTuning.BOARD_WIDTH, board_height: int = MergeTuning.BOARD_HEIGHT, seed_value: int = 0) -> void:
	width = board_width
	height = board_height
	_tiers.resize(width * height)
	_tiers.fill(EMPTY)
	if seed_value != 0:
		_rng.seed = seed_value
	else:
		_rng.randomize()


# --- Queries -------------------------------------------------------------------

## True if [param cell] is on the bench.
func is_inside(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < width and cell.y < height


## Tier of the item in [param cell], or [constant EMPTY] (also off the bench).
func get_tier(cell: Vector2i) -> int:
	if not is_inside(cell):
		return EMPTY
	return _tiers[_index(cell)]


## True if [param cell] is on the bench and holds no item.
func is_empty(cell: Vector2i) -> bool:
	return is_inside(cell) and get_tier(cell) == EMPTY


## Every cell, row by row (handy for loops in views and tests).
func all_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y: int in height:
		for x: int in width:
			cells.append(Vector2i(x, y))
	return cells


## Cells that hold no item.
func empty_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for cell: Vector2i in all_cells():
		if get_tier(cell) == EMPTY:
			cells.append(cell)
	return cells


## True if at least one cell is free for a new part.
func has_empty_cell() -> bool:
	return not empty_cells().is_empty()


## Number of items on the bench.
func item_count() -> int:
	return width * height - empty_cells().size()


## True if dropping the item in [param from] onto [param to] merges them:
## different cells, same tier, and not already the top tier.
func can_merge(from: Vector2i, to: Vector2i) -> bool:
	if from == to:
		return false
	var tier: int = get_tier(from)
	return tier != EMPTY and tier < MergeTuning.MAX_TIER and get_tier(to) == tier


## The first cell holding an item of [param tier], or [constant NO_CELL].
## Lowest tiers come first in hints, so the search is row by row.
func find_tier(tier: int) -> Vector2i:
	for cell: Vector2i in all_cells():
		if get_tier(cell) == tier:
			return cell
	return NO_CELL


## A mergeable pair [from, to] of the lowest tier available, or [] if the
## bench has no two items of the same mergeable tier.
func find_merge_pair() -> Array[Vector2i]:
	var first_of_tier: Dictionary = {}  # tier -> first cell seen
	var best: Array[Vector2i] = []
	var best_tier: int = MergeTuning.MAX_TIER
	for cell: Vector2i in all_cells():
		var tier: int = get_tier(cell)
		if tier == EMPTY or tier >= best_tier:
			continue
		if first_of_tier.has(tier):
			best = [cell, first_of_tier[tier]]
			best_tier = tier
		else:
			first_of_tier[tier] = cell
	return best


## True if any merge is possible.
func has_merge() -> bool:
	return not find_merge_pair().is_empty()


# --- Changes -------------------------------------------------------------------

## Puts an item of [param tier] in [param cell] (overwrites; for setup/tests).
func set_tier(cell: Vector2i, tier: int) -> void:
	if is_inside(cell):
		_tiers[_index(cell)] = clampi(tier, EMPTY, MergeTuning.MAX_TIER)


## Fills the bench from rows of tiers, e.g. [code][[1, 2], [0, 1]][/code].
func load_tiers(rows: Array) -> void:
	_tiers.fill(EMPTY)
	for y: int in mini(rows.size(), height):
		var row: Array = rows[y]
		for x: int in mini(row.size(), width):
			set_tier(Vector2i(x, y), int(row[x]))


## Merges [param from] into [param to]. Returns the new tier in [param to],
## or [constant EMPTY] if the merge is not allowed (nothing changes then).
func merge(from: Vector2i, to: Vector2i) -> int:
	if not can_merge(from, to):
		return EMPTY
	var new_tier: int = get_tier(to) + 1
	set_tier(from, EMPTY)
	set_tier(to, new_tier)
	return new_tier


## Moves [param from] to an empty [param to], or swaps two different items.
## Returns false (and changes nothing) if [param from] is empty, either cell
## is off the bench, or the cells are the same.
func move_or_swap(from: Vector2i, to: Vector2i) -> bool:
	if from == to or not is_inside(from) or not is_inside(to) or get_tier(from) == EMPTY:
		return false
	var moving: int = get_tier(from)
	set_tier(from, get_tier(to))
	set_tier(to, moving)
	return true


## Takes the item out of [param cell] (delivered or shipped) and returns its
## tier ([constant EMPTY] if there was none).
func remove(cell: Vector2i) -> int:
	var tier: int = get_tier(cell)
	set_tier(cell, EMPTY)
	return tier


## The tier the supply crate hands out next (random: mostly 1, sometimes 2).
func roll_supply_tier() -> int:
	return 2 if _rng.randf() < MergeTuning.SUPPLY_TIER_TWO_CHANCE else 1


## Puts a new supply part in a random empty cell. Returns the cell, or
## [constant NO_CELL] when the bench is full (nothing changes then).
func spawn_supply() -> Vector2i:
	var free_cells: Array[Vector2i] = empty_cells()
	if free_cells.is_empty():
		return NO_CELL
	var cell: Vector2i = free_cells[_rng.randi_range(0, free_cells.size() - 1)]
	set_tier(cell, roll_supply_tier())
	return cell


## Random integer in [param from]..[param to] from this bench's generator, so
## orders follow the same seed as spawns.
func random_range(from: int, to: int) -> int:
	return _rng.randi_range(from, to)


func _index(cell: Vector2i) -> int:
	return cell.y * width + cell.x
