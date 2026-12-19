## Pure grid rules for "Café Match" (no nodes, so it can be tested headlessly).
##
## Owns the board: which treat sits in each cell, swapping, finding matches,
## special treats, gravity, refilling and reshuffling. It knows nothing about
## score, moves or drawing - [Match3Round] scores what happens here and
## [Match3BoardView] animates it.
##
## How a move is played (see match3.gd):
## 1. [method is_valid_swap] / [method swap] the two cells.
## 2. Call [method resolve_step] repeatedly. Each call clears whatever matches
##    (and any specials they set off), drops pieces down, refills from the top
##    and returns a [Match3Board.StepResult] describing exactly what moved, so
##    the view can animate it. It returns null once the board is stable.
## 3. If [method has_valid_move] is false, call [method shuffle].
##
## Cells are [Vector2i] (x = column, y = row, row 0 at the top).
class_name Match3Board
extends RefCounted

## Special treats. Created by bigger matches; set off when cleared.
enum Special {
	NONE, ## An ordinary treat.
	LINE_ROW, ## Made by a horizontal match of 4; clears its whole row.
	LINE_COLUMN, ## Made by a vertical match of 4; clears its whole column.
	AREA, ## Made by an L or T shaped match; clears the block around it.
	COLOUR, ## Made by a match of 5; swap it with a treat to clear every treat of that kind.
}

## Kind of the colour clearer. It has no kind of its own, so it never matches.
const COLOUR_KIND: int = -1

## Returned by [method _matchable_kind] for cells that can never be part of a match.
const NO_MATCH_KIND: int = -1

## How many random layouts [method shuffle] tries before re-rolling kinds.
const MAX_SHUFFLE_ATTEMPTS: int = 50

## How many fresh boards [method generate] tries before giving up on
## guaranteeing a move (practically never needed on an 8x8 board).
const MAX_GENERATE_ATTEMPTS: int = 100

## The four directions a piece can be swapped in.
const NEIGHBOUR_OFFSETS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]


## One treat on the board. [member id] is unique for the board's lifetime so
## the view can follow a piece as it moves between cells.
class Piece:
	extends RefCounted
	## Unique id (never reused on this board).
	var id: int
	## Treat kind 0..kind_count-1, or [constant Match3Board.COLOUR_KIND].
	var kind: int
	## A [enum Match3Board.Special] value.
	var special: int

	func _init(p_id: int, p_kind: int, p_special: int) -> void:
		id = p_id
		kind = p_kind
		special = p_special

	## Plain-data copy for animation records.
	func describe(cell: Vector2i) -> Dictionary:
		return {"id": id, "cell": cell, "kind": kind, "special": special}


## Everything that happened in one clear-fall-refill step, for animation and
## scoring. Piece records are dictionaries made by [method Piece.describe]:
## [code]{"id", "cell", "kind", "special"}[/code].
class StepResult:
	extends RefCounted
	## Pieces removed this step (including specials that went off).
	var cleared: Array[Dictionary] = []
	## Specials that went off: [code]{"cell": Vector2i, "special": int}[/code].
	var activations: Array[Dictionary] = []
	## New special pieces created by big matches (placed before gravity).
	var created: Array[Dictionary] = []
	## Pieces that fell: [code]{"id", "from": Vector2i, "to": Vector2i}[/code].
	var falls: Array[Dictionary] = []
	## New pieces dropped in from above. Each also has [code]"start_row"[/code]
	## (a negative row above the board where the drop starts).
	var spawned: Array[Dictionary] = []
	## Number of separate matches found this step.
	var match_count: int = 0


## Columns.
var width: int
## Rows.
var height: int
## Number of ordinary treat kinds.
var kind_count: int

var _cells: Array[Piece] = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _next_id: int = 0
## The two cells of the last swap; big matches there place their special on
## the cell the player moved, which feels intentional.
var _last_swap_cells: Array[Vector2i] = []
## True right after a swap that involves specials, so the next
## [method resolve_step] sets them off even without a match.
var _swap_activation_pending: bool = false


## Creates an empty board. Call [method generate] to fill it.
## Pass [param seed_value] >= 0 for a repeatable board (tests).
func _init(p_width: int = Match3Tuning.BOARD_WIDTH, p_height: int = Match3Tuning.BOARD_HEIGHT,
		p_kind_count: int = Match3Tuning.PIECE_KINDS, seed_value: int = -1) -> void:
	width = p_width
	height = p_height
	kind_count = p_kind_count
	if seed_value >= 0:
		_rng.seed = seed_value
	else:
		_rng.randomize()
	_cells.resize(width * height)


# --- Setup -------------------------------------------------------------------

## Fills the board with ordinary treats so that nothing matches yet but at
## least one swap makes a match.
func generate() -> void:
	for _attempt: int in MAX_GENERATE_ATTEMPTS:
		for y: int in height:
			for x: int in width:
				var cell: Vector2i = Vector2i(x, y)
				_set_piece(cell, _new_piece(_pick_kind_without_match(cell), Special.NONE))
		if has_valid_move():
			break
	_last_swap_cells.clear()
	_swap_activation_pending = false


## Replaces the board with [param rows] (an Array of Arrays of kinds, top row
## first). Used by tests and handy for hand-made puzzles. A kind of
## [constant COLOUR_KIND] places a colour clearer.
func load_kinds(rows: Array) -> void:
	for y: int in height:
		for x: int in width:
			var kind: int = int(rows[y][x])
			var special: int = Special.COLOUR if kind == COLOUR_KIND else Special.NONE
			_set_piece(Vector2i(x, y), _new_piece(kind, special))


## Turns the piece at [param cell] into [param special] (tests / puzzles).
func set_special(cell: Vector2i, special: int) -> void:
	var piece: Piece = get_piece(cell)
	piece.special = special
	if special == Special.COLOUR:
		piece.kind = COLOUR_KIND


# --- Queries -----------------------------------------------------------------

## The piece at [param cell], or null if empty / outside the board.
func get_piece(cell: Vector2i) -> Piece:
	if not is_inside(cell):
		return null
	return _cells[_index(cell)]


## True if [param cell] is on the board.
func is_inside(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < width and cell.y < height


## True if the two cells share an edge.
static func are_adjacent(a: Vector2i, b: Vector2i) -> bool:
	return absi(a.x - b.x) + absi(a.y - b.y) == 1


## True if any line of three or more matching treats is on the board.
func has_matches() -> bool:
	return not find_match_groups().is_empty()


## Every match on the board. Overlapping lines (L / T shapes) are merged into
## one group. Each group is [code]{"kind": int, "cells": Array[Vector2i],
## "runs": Array of {"cells": Array[Vector2i], "horizontal": bool}}[/code].
func find_match_groups() -> Array[Dictionary]:
	var groups: Array[Dictionary] = []
	var group_of_cell: Dictionary = {}  # Vector2i -> index into groups
	for run: Dictionary in _find_runs():
		var target: int = -1
		for cell: Vector2i in run["cells"]:
			if group_of_cell.has(cell):
				target = group_of_cell[cell]
				break
		if target == -1:
			groups.append({"kind": run["kind"], "cells": [] as Array[Vector2i], "runs": []})
			target = groups.size() - 1
		var group: Dictionary = groups[target]
		group["runs"].append(run)
		for cell: Vector2i in run["cells"]:
			if not group_of_cell.has(cell):
				group_of_cell[cell] = target
				group["cells"].append(cell)
	return groups


## True if swapping [param a] and [param b] is allowed: they are adjacent and
## the swap makes a match, uses a colour clearer, or swaps two specials.
func is_valid_swap(a: Vector2i, b: Vector2i) -> bool:
	if not are_adjacent(a, b):
		return false
	var piece_a: Piece = get_piece(a)
	var piece_b: Piece = get_piece(b)
	if piece_a == null or piece_b == null:
		return false
	if _swap_sets_off_specials(piece_a, piece_b):
		return true
	_swap_cells(a, b)
	var makes_match: bool = _has_match_through(a) or _has_match_through(b)
	_swap_cells(a, b)
	return makes_match


## True if the player has at least one valid swap.
func has_valid_move() -> bool:
	return not find_valid_move().is_empty()


## A valid swap as [code][from, to][/code], or an empty array if none.
## Used for the idle hint and for detecting a stuck board.
func find_valid_move() -> Array[Vector2i]:
	for y: int in height:
		for x: int in width:
			var cell: Vector2i = Vector2i(x, y)
			# Only right and down: left/up are the same swaps seen from the neighbour.
			for offset: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
				var other: Vector2i = cell + offset
				if is_inside(other) and is_valid_swap(cell, other):
					return [cell, other]
	return []


# --- Moves -------------------------------------------------------------------

## Swaps two cells if [method is_valid_swap] allows it. Returns whether it did.
## Follow with [method resolve_step] until it returns null.
func swap(a: Vector2i, b: Vector2i) -> bool:
	if not is_valid_swap(a, b):
		return false
	_swap_activation_pending = _swap_sets_off_specials(get_piece(a), get_piece(b))
	_swap_cells(a, b)
	_last_swap_cells = [a, b]
	return true


## Clears matches (and specials they set off), applies gravity and refills.
## Returns what happened, or null when nothing was left to clear.
func resolve_step() -> StepResult:
	var result: StepResult = StepResult.new()
	var to_clear: Dictionary = {}  # Vector2i -> true (used as a set)
	var already_activated: Dictionary = {}  # Vector2i -> true
	if _swap_activation_pending:
		_swap_activation_pending = false
		_collect_swap_activation(to_clear, already_activated, result)

	var creations: Array[Dictionary] = []
	var groups: Array[Dictionary] = find_match_groups()
	result.match_count = groups.size()
	for group: Dictionary in groups:
		for cell: Vector2i in group["cells"]:
			to_clear[cell] = true
		var special: int = _special_for_group(group)
		if special != Special.NONE:
			creations.append({"cell": _special_cell_for_group(group), "kind": group["kind"], "special": special})
	_last_swap_cells.clear()

	if to_clear.is_empty():
		return null
	_set_off_specials(to_clear, already_activated, result)
	_remove_cells(to_clear, result)
	_place_creations(creations, result)
	_apply_gravity(result)
	_refill(result)
	return result


## Rearranges the existing pieces so there is no match and at least one
## valid move. Returns [code]{"id", "from", "to", "kind", "special"}[/code]
## for every piece (kind can change if the board had to be re-rolled).
func shuffle() -> Array[Dictionary]:
	var starting_cells: Dictionary = {}  # piece id -> cell before the shuffle
	var pieces: Array[Piece] = []
	for y: int in height:
		for x: int in width:
			var piece: Piece = get_piece(Vector2i(x, y))
			starting_cells[piece.id] = Vector2i(x, y)
			pieces.append(piece)

	var solved: bool = false
	for _attempt: int in MAX_SHUFFLE_ATTEMPTS:
		_shuffle_array(pieces)
		_place_in_order(pieces)
		if not has_matches() and has_valid_move():
			solved = true
			break
	if not solved:
		_reroll_ordinary_kinds()

	var moves: Array[Dictionary] = []
	for y: int in height:
		for x: int in width:
			var cell: Vector2i = Vector2i(x, y)
			var piece: Piece = get_piece(cell)
			moves.append({"id": piece.id, "from": starting_cells[piece.id], "to": cell,
					"kind": piece.kind, "special": piece.special})
	return moves


# --- Internals: matching -----------------------------------------------------

func _index(cell: Vector2i) -> int:
	return cell.y * width + cell.x


func _set_piece(cell: Vector2i, piece: Piece) -> void:
	_cells[_index(cell)] = piece


func _new_piece(kind: int, special: int) -> Piece:
	_next_id += 1
	return Piece.new(_next_id, kind, special)


func _swap_cells(a: Vector2i, b: Vector2i) -> void:
	var piece_a: Piece = get_piece(a)
	_set_piece(a, get_piece(b))
	_set_piece(b, piece_a)


func _matchable_kind(cell: Vector2i) -> int:
	var piece: Piece = get_piece(cell)
	if piece == null or piece.kind == COLOUR_KIND:
		return NO_MATCH_KIND
	return piece.kind


func _swap_sets_off_specials(piece_a: Piece, piece_b: Piece) -> bool:
	if piece_a.special == Special.COLOUR or piece_b.special == Special.COLOUR:
		return true
	return piece_a.special != Special.NONE and piece_b.special != Special.NONE


## Every straight line of MIN_MATCH_LENGTH+ equal kinds:
## [code]{"kind", "cells": Array[Vector2i], "horizontal": bool}[/code].
func _find_runs() -> Array[Dictionary]:
	var runs: Array[Dictionary] = []
	for y: int in height:
		_collect_runs_along(Vector2i(0, y), Vector2i.RIGHT, width, true, runs)
	for x: int in width:
		_collect_runs_along(Vector2i(x, 0), Vector2i.DOWN, height, false, runs)
	return runs


func _collect_runs_along(start: Vector2i, step: Vector2i, length: int, horizontal: bool, runs: Array[Dictionary]) -> void:
	var run_cells: Array[Vector2i] = []
	var run_kind: int = NO_MATCH_KIND
	for i: int in length + 1:  # one extra pass flushes the last run
		var cell: Vector2i = start + step * i
		var kind: int = _matchable_kind(cell) if i < length else NO_MATCH_KIND
		if kind != NO_MATCH_KIND and kind == run_kind:
			run_cells.append(cell)
			continue
		if run_cells.size() >= Match3Tuning.MIN_MATCH_LENGTH:
			runs.append({"kind": run_kind, "cells": run_cells, "horizontal": horizontal})
		run_cells = [cell]
		run_kind = kind


## Cheap check used while testing swaps: is [param cell] part of a line of 3+?
func _has_match_through(cell: Vector2i) -> bool:
	var kind: int = _matchable_kind(cell)
	if kind == NO_MATCH_KIND:
		return false
	for axis: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
		var count: int = 1 + _count_same(cell, axis, kind) + _count_same(cell, -axis, kind)
		if count >= Match3Tuning.MIN_MATCH_LENGTH:
			return true
	return false


func _count_same(cell: Vector2i, direction: Vector2i, kind: int) -> int:
	var count: int = 0
	var next: Vector2i = cell + direction
	while _matchable_kind(next) == kind:
		count += 1
		next += direction
	return count


func _pick_kind_without_match(cell: Vector2i) -> int:
	# Filling runs left-to-right, top-to-bottom, so only the two cells to the
	# left and the two above can complete a line with this one.
	var banned: Array[int] = []
	for direction: Vector2i in [Vector2i.LEFT, Vector2i.UP]:
		var near: int = _matchable_kind(cell + direction)
		if near != NO_MATCH_KIND and near == _matchable_kind(cell + direction * 2):
			banned.append(near)
	var allowed: Array[int] = []
	for kind: int in kind_count:
		if not banned.has(kind):
			allowed.append(kind)
	return allowed[_rng.randi_range(0, allowed.size() - 1)]


# --- Internals: specials -----------------------------------------------------

func _special_for_group(group: Dictionary) -> int:
	var longest: int = 0
	var has_horizontal: bool = false
	var has_vertical: bool = false
	var longest_is_horizontal: bool = false
	for run: Dictionary in group["runs"]:
		var run_length: int = run["cells"].size()
		if run_length > longest:
			longest = run_length
			longest_is_horizontal = run["horizontal"]
		if run["horizontal"]:
			has_horizontal = true
		else:
			has_vertical = true
	if longest >= Match3Tuning.COLOUR_MATCH_LENGTH:
		return Special.COLOUR
	if has_horizontal and has_vertical:
		return Special.AREA
	if longest >= Match3Tuning.LINE_MATCH_LENGTH:
		return Special.LINE_ROW if longest_is_horizontal else Special.LINE_COLUMN
	return Special.NONE


## Where a group's new special appears: the cell the player swapped into if
## it is part of the group, else the corner of an L/T, else the middle.
func _special_cell_for_group(group: Dictionary) -> Vector2i:
	var cells: Array[Vector2i] = group["cells"]
	for swapped: Vector2i in _last_swap_cells:
		if cells.has(swapped):
			return swapped
	var seen: Dictionary = {}
	var longest_run: Array = []
	for run: Dictionary in group["runs"]:
		if run["cells"].size() > longest_run.size():
			longest_run = run["cells"]
		for cell: Vector2i in run["cells"]:
			if seen.has(cell):
				return cell  # shared by two runs: the corner of an L / T
			seen[cell] = true
	return longest_run[floori(longest_run.size() / 2.0)]


func _collect_swap_activation(to_clear: Dictionary, already_activated: Dictionary, result: StepResult) -> void:
	var cell_a: Vector2i = _last_swap_cells[0]
	var cell_b: Vector2i = _last_swap_cells[1]
	var piece_a: Piece = get_piece(cell_a)
	var piece_b: Piece = get_piece(cell_b)
	to_clear[cell_a] = true
	to_clear[cell_b] = true
	if piece_a.special == Special.COLOUR and piece_b.special == Special.COLOUR:
		# Two colour clearers: clear the whole board.
		for y: int in height:
			for x: int in width:
				to_clear[Vector2i(x, y)] = true
		_mark_activated(cell_a, Special.COLOUR, already_activated, result)
		_mark_activated(cell_b, Special.COLOUR, already_activated, result)
		return
	for pair: Array in [[cell_a, piece_a, piece_b], [cell_b, piece_b, piece_a]]:
		var bomb: Piece = pair[1]
		var partner: Piece = pair[2]
		if bomb.special == Special.COLOUR:
			_mark_activated(pair[0], Special.COLOUR, already_activated, result)
			_add_cells_of_kind(partner.kind, to_clear)
	# Any other specials in to_clear are set off by _set_off_specials.


func _mark_activated(cell: Vector2i, special: int, already_activated: Dictionary, result: StepResult) -> void:
	already_activated[cell] = true
	result.activations.append({"cell": cell, "special": special})


## Spreads [param to_clear] through every special it contains, repeatedly,
## so specials can set each other off in a chain.
func _set_off_specials(to_clear: Dictionary, already_activated: Dictionary, result: StepResult) -> void:
	var queue: Array = to_clear.keys()
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_back()
		var piece: Piece = get_piece(cell)
		if piece == null or piece.special == Special.NONE or already_activated.has(cell):
			continue
		_mark_activated(cell, piece.special, already_activated, result)
		for hit: Vector2i in _cells_hit_by(cell, piece):
			if not to_clear.has(hit):
				to_clear[hit] = true
				queue.append(hit)


func _cells_hit_by(cell: Vector2i, piece: Piece) -> Array[Vector2i]:
	var hits: Array[Vector2i] = []
	match piece.special:
		Special.LINE_ROW:
			for x: int in width:
				hits.append(Vector2i(x, cell.y))
		Special.LINE_COLUMN:
			for y: int in height:
				hits.append(Vector2i(cell.x, y))
		Special.AREA:
			var radius: int = Match3Tuning.AREA_RADIUS
			for dy: int in range(-radius, radius + 1):
				for dx: int in range(-radius, radius + 1):
					var hit: Vector2i = cell + Vector2i(dx, dy)
					if is_inside(hit):
						hits.append(hit)
		Special.COLOUR:
			# Set off by a blast rather than a swap: take the most common kind.
			var kind_cells: Dictionary = {}
			_add_cells_of_kind(_most_common_kind(), kind_cells)
			for hit: Vector2i in kind_cells:
				hits.append(hit)
	return hits


func _add_cells_of_kind(kind: int, to_clear: Dictionary) -> void:
	for y: int in height:
		for x: int in width:
			var cell: Vector2i = Vector2i(x, y)
			var piece: Piece = get_piece(cell)
			if piece != null and piece.kind == kind:
				to_clear[cell] = true


func _most_common_kind() -> int:
	var counts: Array[int] = []
	counts.resize(kind_count)
	for piece: Piece in _cells:
		if piece != null and piece.kind >= 0:
			counts[piece.kind] += 1
	return counts.find(counts.max())


# --- Internals: clearing, gravity, refill ------------------------------------

func _remove_cells(to_clear: Dictionary, result: StepResult) -> void:
	for cell: Vector2i in to_clear:
		var piece: Piece = get_piece(cell)
		if piece != null:
			result.cleared.append(piece.describe(cell))
			_set_piece(cell, null)


func _place_creations(creations: Array[Dictionary], result: StepResult) -> void:
	for creation: Dictionary in creations:
		var special: int = creation["special"]
		var kind: int = COLOUR_KIND if special == Special.COLOUR else int(creation["kind"])
		var piece: Piece = _new_piece(kind, special)
		_set_piece(creation["cell"], piece)
		result.created.append(piece.describe(creation["cell"]))


func _apply_gravity(result: StepResult) -> void:
	for x: int in width:
		var landing_row: int = height - 1
		for y: int in range(height - 1, -1, -1):
			var from: Vector2i = Vector2i(x, y)
			var piece: Piece = get_piece(from)
			if piece == null:
				continue
			var to: Vector2i = Vector2i(x, landing_row)
			if to != from:
				_set_piece(to, piece)
				_set_piece(from, null)
				result.falls.append({"id": piece.id, "from": from, "to": to})
			landing_row -= 1


func _refill(result: StepResult) -> void:
	for x: int in width:
		var empty_count: int = 0
		while empty_count < height and get_piece(Vector2i(x, empty_count)) == null:
			empty_count += 1
		for y: int in empty_count:
			var cell: Vector2i = Vector2i(x, y)
			var piece: Piece = _new_piece(_rng.randi_range(0, kind_count - 1), Special.NONE)
			_set_piece(cell, piece)
			var record: Dictionary = piece.describe(cell)
			record["start_row"] = y - empty_count
			result.spawned.append(record)


# --- Internals: shuffling ----------------------------------------------------

func _shuffle_array(pieces: Array[Piece]) -> void:
	# Fisher-Yates with our own RNG so seeded boards stay repeatable.
	for i: int in range(pieces.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var temp: Piece = pieces[i]
		pieces[i] = pieces[j]
		pieces[j] = temp


func _place_in_order(pieces: Array[Piece]) -> void:
	for i: int in pieces.size():
		_cells[i] = pieces[i]


## Last resort when no arrangement works: give ordinary pieces new kinds.
func _reroll_ordinary_kinds() -> void:
	for _attempt: int in MAX_GENERATE_ATTEMPTS:
		for y: int in height:
			for x: int in width:
				var cell: Vector2i = Vector2i(x, y)
				var piece: Piece = get_piece(cell)
				if piece.special == Special.NONE:
					piece.kind = _pick_kind_without_match(cell)
		if not has_matches() and has_valid_move():
			return
