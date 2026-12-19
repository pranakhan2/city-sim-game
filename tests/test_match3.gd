## Smoke tests for the Café Match board rules (Match3Board, no nodes).
extends TestCase

## Fixed seed so any failure is repeatable.
const SEED: int = 1234

## Shorthand kinds for hand-made layouts.
const A: int = 0
const B: int = 1
const C: int = 2
const D: int = 3

## A 4x4 board with no match. Swapping (1,0)<->(1,1) moves the A at (1,1)
## up into the top row, making A A A; plain swaps elsewhere do nothing.
const NEAR_MATCH_LAYOUT: Array = [
	[A, B, A, C],
	[B, A, C, D],
	[C, D, B, A],
	[D, C, D, B],
]


func _small_board() -> Match3Board:
	var board: Match3Board = Match3Board.new(4, 4, 4, SEED)
	board.load_kinds(NEAR_MATCH_LAYOUT)
	return board


func _board_is_full(board: Match3Board) -> bool:
	for y: int in board.height:
		for x: int in board.width:
			if board.get_piece(Vector2i(x, y)) == null:
				return false
	return true


func test_generated_boards_start_without_matches_and_with_a_move() -> void:
	for seed_offset: int in 20:
		var board: Match3Board = Match3Board.new(8, 8, 6, SEED + seed_offset)
		board.generate()
		assert_true(_board_is_full(board), "board %d is full" % seed_offset)
		assert_false(board.has_matches(), "board %d has no starting match" % seed_offset)
		assert_true(board.has_valid_move(), "board %d has a valid move" % seed_offset)


func test_swap_validity() -> void:
	var board: Match3Board = _small_board()
	assert_false(board.has_matches(), "layout starts without a match")
	assert_true(board.is_valid_swap(Vector2i(1, 0), Vector2i(1, 1)), "swap that makes A A A is valid")
	assert_false(board.is_valid_swap(Vector2i(0, 0), Vector2i(0, 1)), "swap with no match is invalid")
	assert_false(board.is_valid_swap(Vector2i(0, 0), Vector2i(2, 0)), "non-adjacent swap is invalid")
	assert_false(board.swap(Vector2i(0, 0), Vector2i(0, 1)), "invalid swap is refused")
	assert_eq(board.get_piece(Vector2i(0, 0)).kind, A, "refused swap changes nothing")


func test_match_clears_then_gravity_and_refill_fill_the_board() -> void:
	var board: Match3Board = _small_board()
	var falling_id: int = board.get_piece(Vector2i(0, 1)).id  # not in the match row, stays put
	assert_true(board.swap(Vector2i(1, 0), Vector2i(1, 1)), "swap accepted")
	var step: Match3Board.StepResult = board.resolve_step()
	assert_true(step != null, "the swap produced a clear")
	assert_eq(step.match_count, 1, "one match")
	assert_eq(step.cleared.size(), 3, "three pieces cleared")
	assert_eq(step.spawned.size(), 3, "three new pieces dropped in")
	assert_true(_board_is_full(board), "board is full after refill")
	assert_eq(board.get_piece(Vector2i(0, 1)).id, falling_id, "pieces below the cleared top row stay put")
	# Resolve any cascades; eventually the board settles.
	var safety: int = 50
	while board.resolve_step() != null and safety > 0:
		safety -= 1
	assert_false(board.has_matches(), "board settles with no matches left")


func test_gravity_moves_pieces_down_into_gaps() -> void:
	# Vertical match in column 0 rows 1..3: the piece above (row 0) must fall to row 3.
	var board: Match3Board = Match3Board.new(4, 4, 4, SEED)
	board.load_kinds([
		[B, C, D, C],
		[A, B, C, D],
		[A, C, D, B],
		[A, D, B, C],
	])
	var top_id: int = board.get_piece(Vector2i(0, 0)).id
	var step: Match3Board.StepResult = board.resolve_step()
	assert_eq(step.cleared.size(), 3, "vertical three cleared")
	assert_eq(board.get_piece(Vector2i(0, 3)).id, top_id, "top piece fell to the bottom")
	assert_eq(step.falls.size(), 1, "one piece fell")


func test_match_of_four_creates_a_line_clearer() -> void:
	var board: Match3Board = Match3Board.new(5, 3, 4, SEED)
	board.load_kinds([
		[A, A, A, A, B],
		[B, C, D, B, C],
		[C, D, B, C, D],
	])
	var step: Match3Board.StepResult = board.resolve_step()
	assert_eq(step.created.size(), 1, "a special was created")
	assert_eq(step.created[0]["special"], Match3Board.Special.LINE_ROW, "horizontal four makes a row clearer")


func test_colour_clearer_swap_is_valid_and_clears_that_kind() -> void:
	var board: Match3Board = _small_board()
	board.set_special(Vector2i(0, 0), Match3Board.Special.COLOUR)
	assert_true(board.is_valid_swap(Vector2i(0, 0), Vector2i(1, 0)), "colour clearer can swap with anything")
	var kind_b_count: int = 0
	for y: int in board.height:
		for x: int in board.width:
			if board.get_piece(Vector2i(x, y)).kind == B:
				kind_b_count += 1
	board.swap(Vector2i(0, 0), Vector2i(1, 0))
	var step: Match3Board.StepResult = board.resolve_step()
	# Every B plus the clearer itself (possibly more if the swap also matched).
	assert_true(step.cleared.size() >= kind_b_count + 1, "every B and the clearer were cleared")


func test_valid_move_detection_and_shuffle() -> void:
	# Every row holds four different kinds and every column alternates two,
	# so no single swap can line up three.
	var board: Match3Board = Match3Board.new(4, 4, 4, SEED)
	board.load_kinds([
		[A, B, C, D],
		[C, D, A, B],
		[A, B, C, D],
		[C, D, A, B],
	])
	assert_false(board.has_valid_move(), "stuck board has no move")
	assert_true(board.find_valid_move().is_empty(), "no hint either")
	var stuck: Match3Board = Match3Board.new(4, 4, 4, SEED)
	stuck.load_kinds(NEAR_MATCH_LAYOUT)
	assert_eq(stuck.find_valid_move().size(), 2, "hint is a pair of cells")
	var moves: Array[Dictionary] = board.shuffle()
	assert_eq(moves.size(), 16, "shuffle reports every piece")
	assert_false(board.has_matches(), "shuffled board has no match")
	assert_true(board.has_valid_move(), "shuffled board has a move")
