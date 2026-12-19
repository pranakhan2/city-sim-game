## One round of "Foundation Fit": the tray, placements, score and combos (no nodes).
##
## [BlocksBoard] knows the grid; this class knows the round around it - which
## pieces are in the tray, how many placements are left, how a placement is
## scored and when the round is over. The scene (blocks.gd) only shows it.
##
## Tested headlessly in tests/test_blocks.gd.
class_name BlocksRound
extends RefCounted


## Points earned by one placement, split up so the view can show each part.
class PlacementScore:
	extends RefCounted
	## Points for the cells laid down (never multiplied).
	var placement_points: int = 0
	## Points for the lines cleared, after the combo multiplier.
	var line_points: int = 0
	## Points for blueprints cleared, after the combo multiplier.
	var blueprint_points: int = 0
	## Combo multiplier used, in percent (100 = no bonus).
	var multiplier_percent: int = 100
	## Clearing streak after this placement (0 = no streak).
	var streak: int = 0
	## Lines cleared by this placement.
	var lines: int = 0

	## Everything this placement earned.
	func total() -> int:
		return placement_points + line_points + blueprint_points


## The foundation grid of this round.
var board: BlocksBoard

## Tray slots: a [BlocksPiece], or null once that piece has been placed.
var tray: Array[BlocksPiece] = []

## Points earned so far.
var score: int = 0

## Placements the player still has.
var placements_left: int = BlocksTuning.PLACEMENTS_PER_ROUND

## Placements in a row (with grace, see [constant BlocksTuning.COMBO_GRACE_PLACEMENTS])
## that cleared at least one line.
var streak: int = 0

var _misses_since_clear: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


## Starts a fresh round on an empty board. A [param seed_value] of 0 picks a
## random seed; any other value makes the whole round repeatable (tests).
func start(seed_value: int = 0) -> void:
	if seed_value == 0:
		_rng.randomize()
	else:
		_rng.seed = seed_value
	board = BlocksBoard.new()
	score = 0
	placements_left = BlocksTuning.PLACEMENTS_PER_ROUND
	streak = 0
	_misses_since_clear = 0
	board.top_up_blueprints(BlocksTuning.BLUEPRINT_TARGET_COUNT, _rng)
	deal_tray()


# --- Tray --------------------------------------------------------------------------

## Fills the tray with new random pieces (never more than the placements
## left, so the round never ends with unusable pieces in hand).
## If none of them would fit but some library shape does, one random slot is
## swapped for a fitting shape, so a deal never ends the round by bad luck
## alone. Returns the new tray.
func deal_tray() -> Array[BlocksPiece]:
	tray.clear()
	var count: int = mini(BlocksTuning.TRAY_SIZE, placements_left)
	var all_shapes: Array[int] = []
	for index: int in BlocksPiece.shape_count():
		all_shapes.append(index)
	for _slot: int in count:
		tray.append(_random_piece(all_shapes))
	if count > 0 and not any_tray_piece_fits():
		var fitting: Array[int] = _fitting_shapes()
		if not fitting.is_empty():
			tray[_rng.randi_range(0, count - 1)] = _random_piece(fitting)
	return tray


## True once every tray piece has been placed.
func is_tray_empty() -> bool:
	for piece: BlocksPiece in tray:
		if piece != null:
			return false
	return true


## True if the tray piece in [param slot] can go somewhere on the board.
func tray_piece_fits(slot: int) -> bool:
	return slot >= 0 and slot < tray.size() and tray[slot] != null and board.fits_anywhere(tray[slot])


## True if at least one remaining tray piece fits somewhere.
func any_tray_piece_fits() -> bool:
	for slot: int in tray.size():
		if tray_piece_fits(slot):
			return true
	return false


# --- Placing -----------------------------------------------------------------------

## True if the tray piece in [param slot] may go at [param origin] right now.
func can_place(slot: int, origin: Vector2i) -> bool:
	if is_over() or slot < 0 or slot >= tray.size() or tray[slot] == null:
		return false
	return board.can_place(tray[slot], origin)


## Places the tray piece in [param slot] at [param origin], scores it, tops
## up blueprints and deals a new tray when the last piece went down.
## Returns {"result": BlocksBoard.PlaceResult, "score": PlacementScore,
## "new_blueprints": Array[Vector2i], "dealt": bool}, or {} if refused.
func place(slot: int, origin: Vector2i) -> Dictionary:
	if not can_place(slot, origin):
		return {}
	var piece: BlocksPiece = tray[slot]
	var result: BlocksBoard.PlaceResult = board.place(piece, origin)
	tray[slot] = null
	placements_left -= 1
	var placement_score: PlacementScore = score_placement(piece.cell_count(), result.line_count(), result.cleared_blueprints.size())
	score += placement_score.total()
	var new_blueprints: Array[Vector2i] = []
	if result.line_count() > 0:
		new_blueprints = board.top_up_blueprints(BlocksTuning.BLUEPRINT_TARGET_COUNT, _rng)
	var dealt: bool = false
	if is_tray_empty() and placements_left > 0:
		deal_tray()
		dealt = true
	return {"result": result, "score": placement_score, "new_blueprints": new_blueprints, "dealt": dealt}


## Works out the points for a placement of [param cells_placed] cells that
## cleared [param lines] lines and [param blueprints_cleared] blueprints, and
## advances the combo streak. Does not add to [member score] ([method place] does).
func score_placement(cells_placed: int, lines: int, blueprints_cleared: int) -> PlacementScore:
	_advance_streak(lines > 0)
	var result: PlacementScore = PlacementScore.new()
	result.lines = lines
	result.streak = streak
	result.placement_points = cells_placed * BlocksTuning.POINTS_PER_CELL_PLACED
	if lines > 0:
		result.multiplier_percent = combo_percent(streak)
		result.line_points = line_points(lines) * result.multiplier_percent / 100
		result.blueprint_points = blueprints_cleared * BlocksTuning.BLUEPRINT_POINTS * result.multiplier_percent / 100
	return result


## Base points (before the combo) for clearing [param lines] lines at once:
## the "triangle" 1, 3, 6, 10 ... times [constant BlocksTuning.POINTS_PER_LINE].
static func line_points(lines: int) -> int:
	return BlocksTuning.POINTS_PER_LINE * lines * (lines + 1) / 2


## Combo multiplier in percent for clearing streak [param streak_length].
static func combo_percent(streak_length: int) -> int:
	if streak_length <= 1:
		return 100
	return mini(100 + (streak_length - 1) * BlocksTuning.COMBO_STEP_PERCENT, BlocksTuning.MAX_COMBO_PERCENT)


## True once the placements are used up or no tray piece fits anywhere.
func is_over() -> bool:
	return placements_left <= 0 or not any_tray_piece_fits()


# --- Internals ---------------------------------------------------------------------

func _advance_streak(cleared: bool) -> void:
	if cleared:
		streak += 1
		_misses_since_clear = 0
		return
	_misses_since_clear += 1
	if _misses_since_clear > BlocksTuning.COMBO_GRACE_PLACEMENTS:
		streak = 0


## Library shapes that fit somewhere on the board right now.
func _fitting_shapes() -> Array[int]:
	var fitting: Array[int] = []
	for index: int in BlocksPiece.shape_count():
		if board.fits_anywhere(BlocksPiece.new(index)):
			fitting.append(index)
	return fitting


## A piece of a weighted-random shape from [param shape_indices] in a random material.
func _random_piece(shape_indices: Array[int]) -> BlocksPiece:
	var total_weight: int = 0
	for index: int in shape_indices:
		total_weight += BlocksPiece.shape_weight(index)
	var roll: int = _rng.randi_range(1, total_weight)
	var chosen: int = shape_indices[shape_indices.size() - 1]
	for index: int in shape_indices:
		roll -= BlocksPiece.shape_weight(index)
		if roll <= 0:
			chosen = index
			break
	return BlocksPiece.new(chosen, _rng.randi_range(0, BlocksTuning.MATERIAL_COUNT - 1))
