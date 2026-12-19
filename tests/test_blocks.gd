## Smoke tests for the "Foundation Fit" block puzzle rules
## (minigames/blocks/blocks_board.gd and blocks_round.gd, no nodes).
extends TestCase

## Fixed seed so every run deals the same pieces.
const SEED: int = 777

## Any material will do for hand-made boards.
const MATERIAL: int = 0


## Library index of the shape whose name is [param shape_name].
func _shape(shape_name: String) -> int:
	for index: int in BlocksTuning.PIECE_LIBRARY.size():
		if BlocksTuning.PIECE_LIBRARY[index]["name"] == shape_name:
			return index
	assert_true(false, "library has a shape named %s" % shape_name)
	return 0


func _piece(shape_name: String) -> BlocksPiece:
	return BlocksPiece.new(_shape(shape_name), MATERIAL)


## Fills row [param y] except the cells in [param gaps].
func _fill_row(board: BlocksBoard, y: int, gaps: Array[int]) -> void:
	for x: int in board.width:
		if not gaps.has(x):
			board.set_cell(Vector2i(x, y), MATERIAL)


func test_library_shapes_are_one_to_five_cells() -> void:
	for index: int in BlocksPiece.shape_count():
		var piece: BlocksPiece = BlocksPiece.new(index)
		assert_true(piece.cell_count() >= 1 and piece.cell_count() <= 5, "shape %d has 1-5 cells" % index)
		assert_true(BlocksPiece.shape_weight(index) > 0, "shape %d can be dealt" % index)
	var bracket: BlocksPiece = _piece("bracket_a")
	assert_eq(bracket.extent, Vector2i(3, 2), "bracket bounding box")
	assert_eq(bracket.cell_count(), 4, "bracket cell count")


func test_fit_check() -> void:
	var board: BlocksBoard = BlocksBoard.new()
	var slab: BlocksPiece = _piece("slab_2x2")
	assert_true(board.can_place(slab, Vector2i(0, 0)), "fits in an empty corner")
	assert_true(board.can_place(slab, Vector2i(board.width - 2, board.height - 2)), "fits in the far corner")
	assert_false(board.can_place(slab, Vector2i(board.width - 1, 0)), "does not hang off the right edge")
	assert_false(board.can_place(slab, Vector2i(-1, 0)), "does not hang off the left edge")
	board.set_cell(Vector2i(1, 1), MATERIAL)
	assert_false(board.can_place(slab, Vector2i(0, 0)), "does not overlap a block")
	# A "gappy" shape may straddle a block that sits in its gap.
	var corner: BlocksPiece = _piece("corner_3_a")  # ## / #.
	assert_true(board.can_place(corner, Vector2i(0, 0)), "corner wraps around the block in its gap")


func test_placement_without_clear() -> void:
	var board: BlocksBoard = BlocksBoard.new()
	var result: BlocksBoard.PlaceResult = board.place(_piece("beam_3_flat"), Vector2i(2, 3))
	assert_true(result != null, "placement accepted")
	assert_eq(result.placed_cells.size(), 3, "three cells placed")
	assert_eq(result.line_count(), 0, "nothing cleared")
	assert_eq(board.filled_count(), 3, "three cells filled")
	assert_true(board.place(_piece("peg"), Vector2i(3, 3)) == null, "overlapping placement refused")
	assert_eq(board.filled_count(), 3, "refused placement changes nothing")


func test_row_and_column_clear_together() -> void:
	var board: BlocksBoard = BlocksBoard.new()
	_fill_row(board, 4, [0])
	for y: int in board.height:
		if y != 4:
			board.set_cell(Vector2i(0, y), MATERIAL)
	# Row 4 and column 0 now both miss only the cell where they cross.
	board.blueprints = {Vector2i(3, 4): true}
	var result: BlocksBoard.PlaceResult = board.place(_piece("peg"), Vector2i(0, 4))
	assert_eq(result.cleared_rows, [4] as Array[int], "row 4 cleared")
	assert_eq(result.cleared_columns, [0] as Array[int], "column 0 cleared")
	assert_eq(result.cleared_cells.size(), board.width + board.height - 1, "crossing cell cleared once")
	assert_eq(board.filled_count(), 0, "board is empty afterwards")
	assert_eq(result.cleared_blueprints, [Vector2i(3, 4)] as Array[Vector2i], "blueprint in the row cleared")
	assert_true(board.blueprints.is_empty(), "cleared blueprint is used up")


func test_preview_matches_placement() -> void:
	var board: BlocksBoard = BlocksBoard.new()
	_fill_row(board, 2, [5, 6])
	var preview: Dictionary = board.preview_clears(_piece("pair_flat"), Vector2i(5, 2))
	assert_eq(preview["rows"], [2] as Array[int], "preview shows the row")
	assert_eq(board.filled_count(), board.width - 2, "preview leaves the board alone")
	assert_eq(board.place(_piece("pair_flat"), Vector2i(5, 2)).cleared_rows, [2] as Array[int], "placement clears it")


func test_combo_scoring() -> void:
	assert_eq(BlocksRound.line_points(1), BlocksTuning.POINTS_PER_LINE, "one line")
	assert_eq(BlocksRound.line_points(2), BlocksTuning.POINTS_PER_LINE * 3, "two lines pay triple")
	var round_rules: BlocksRound = BlocksRound.new()
	round_rules.start(SEED)
	var first: BlocksRound.PlacementScore = round_rules.score_placement(3, 1, 0)
	assert_eq(first.multiplier_percent, 100, "first clear has no combo")
	assert_eq(first.total(), 3 * BlocksTuning.POINTS_PER_CELL_PLACED + BlocksTuning.POINTS_PER_LINE, "first clear points")
	# Misses within the grace keep the streak alive.
	for _miss: int in BlocksTuning.COMBO_GRACE_PLACEMENTS:
		assert_eq(round_rules.score_placement(1, 0, 0).total(), BlocksTuning.POINTS_PER_CELL_PLACED, "a miss only pays its cells")
	var second: BlocksRound.PlacementScore = round_rules.score_placement(1, 2, 1)
	var percent: int = 100 + BlocksTuning.COMBO_STEP_PERCENT
	assert_eq(second.multiplier_percent, percent, "second clear in a streak is boosted")
	assert_eq(second.line_points, BlocksRound.line_points(2) * percent / 100, "lines boosted")
	assert_eq(second.blueprint_points, BlocksTuning.BLUEPRINT_POINTS * percent / 100, "blueprint boosted")
	# Too many misses break the streak.
	for _miss: int in BlocksTuning.COMBO_GRACE_PLACEMENTS + 1:
		round_rules.score_placement(1, 0, 0)
	assert_eq(round_rules.streak, 0, "streak broken")
	assert_eq(round_rules.score_placement(1, 1, 0).multiplier_percent, 100, "fresh streak starts at x1")
	assert_eq(BlocksRound.combo_percent(100), BlocksTuning.MAX_COMBO_PERCENT, "combo is capped")


func test_no_fit_detection_ends_the_round() -> void:
	var round_rules: BlocksRound = BlocksRound.new()
	round_rules.start(SEED)
	assert_false(round_rules.is_over(), "a fresh round is not over")
	# Fill everything but a checkerboard of single holes: only a peg could fit.
	var board: BlocksBoard = round_rules.board
	for y: int in board.height:
		for x: int in board.width:
			if (x + y) % 2 == 0:
				board.set_cell(Vector2i(x, y), MATERIAL)
	round_rules.tray = [_piece("pair_flat"), _piece("slab_2x2"), null] as Array[BlocksPiece]
	assert_false(round_rules.any_tray_piece_fits(), "no tray piece fits")
	assert_true(round_rules.is_over(), "round is over when nothing fits")
	round_rules.tray[2] = _piece("peg")
	assert_false(round_rules.is_over(), "a peg still fits")


func test_deal_guarantees_a_fitting_piece_when_possible() -> void:
	for seed_offset: int in 30:
		var round_rules: BlocksRound = BlocksRound.new()
		round_rules.start(SEED + seed_offset)
		# Leave only single holes, so a peg is the only shape that can go down.
		for y: int in round_rules.board.height:
			for x: int in round_rules.board.width:
				if (x + y) % 2 == 0:
					round_rules.board.set_cell(Vector2i(x, y), MATERIAL)
		round_rules.deal_tray()
		assert_eq(round_rules.tray.size(), BlocksTuning.TRAY_SIZE, "a full tray is dealt")
		assert_true(round_rules.any_tray_piece_fits(), "deal %d includes a fitting piece" % seed_offset)


func test_placing_the_whole_tray_deals_a_new_one() -> void:
	var round_rules: BlocksRound = BlocksRound.new()
	round_rules.start(SEED)
	for slot: int in BlocksTuning.TRAY_SIZE:
		var spot: Array[Vector2i] = round_rules.board.find_fit(round_rules.tray[slot])
		var outcome: Dictionary = round_rules.place(slot, spot[0])
		assert_false(outcome.is_empty(), "piece %d placed" % slot)
		assert_eq(bool(outcome["dealt"]), slot == BlocksTuning.TRAY_SIZE - 1, "new tray only after the last piece")
	assert_false(round_rules.is_tray_empty(), "fresh tray dealt")
	assert_eq(round_rules.placements_left, BlocksTuning.PLACEMENTS_PER_ROUND - BlocksTuning.TRAY_SIZE, "placements counted")
	assert_true(round_rules.score > 0, "placing scores points")
