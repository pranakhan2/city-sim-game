## Smoke tests for the Library Memory rules (minigames/memory/memory_rules.gd).
extends TestCase

## Fixed seed so every run deals the same decks.
const SEED: int = 42

var _rules: MemoryRules


func before_each() -> void:
	_rules = MemoryRules.new()
	_rules.start_round(SEED)


func test_every_board_holds_exact_pairs() -> void:
	for board: int in _rules.board_count():
		var counts: Dictionary = {}
		for icon_id: int in _rules.cards:
			counts[icon_id] = int(counts.get(icon_id, 0)) + 1
		var size: Vector2i = _rules.board_size()
		assert_eq(_rules.cards.size(), size.x * size.y, "board %d card count" % board)
		assert_eq(counts.size(), _rules.pair_count(), "board %d distinct icons" % board)
		for icon_id: int in counts:
			assert_eq(counts[icon_id], 2, "board %d icon %d appears twice" % [board, icon_id])
		_rules.advance_to_next_board()


func test_match_stays_up_and_scores() -> void:
	var pair: Array[int] = _find_pair()
	assert_eq(_rules.flip(pair[0]), MemoryRules.FlipOutcome.FIRST_CARD)
	assert_eq(_rules.flip(pair[0]), MemoryRules.FlipOutcome.IGNORED, "same card twice is ignored")
	assert_eq(_rules.flip(pair[1]), MemoryRules.FlipOutcome.MATCH)
	assert_eq(_rules.states[pair[0]], MemoryRules.CardState.MATCHED)
	assert_eq(_rules.score, MemoryRules.POINTS_PER_PAIR, "first match has no streak bonus")
	assert_eq(_rules.flip(pair[1]), MemoryRules.FlipOutcome.IGNORED, "matched cards cannot flip")


func test_mismatch_resets_streak_and_flips_back() -> void:
	var pair: Array[int] = _find_pair()
	_rules.flip(pair[0])
	_rules.flip(pair[1])
	assert_eq(_rules.streak, 1)
	var wrong: Array[int] = _find_mismatch()
	_rules.flip(wrong[0])
	assert_eq(_rules.flip(wrong[1]), MemoryRules.FlipOutcome.MISMATCH)
	assert_eq(_rules.streak, 0, "mismatch breaks the streak")
	assert_true(_rules.has_pending_mismatch())
	# A third tap turns the wrong pair back before revealing the new card.
	var third: int = _first_hidden_except(wrong)
	assert_eq(_rules.flip(third), MemoryRules.FlipOutcome.FIRST_CARD)
	assert_eq(_rules.states[wrong[0]], MemoryRules.CardState.HIDDEN)
	assert_eq(_rules.states[wrong[1]], MemoryRules.CardState.HIDDEN)


func test_streak_bonus_grows() -> void:
	assert_eq(MemoryRules.streak_bonus_for(1), 0)
	assert_eq(MemoryRules.streak_bonus_for(3), MemoryRules.STREAK_BONUS_PER_STEP * 2)
	assert_eq(MemoryRules.streak_bonus_for(1000), MemoryRules.MAX_STREAK_BONUS, "bonus is capped")


func test_clearing_boards_advances_and_ends_round() -> void:
	for board: int in _rules.board_count():
		assert_false(_rules.is_board_cleared())
		for _pair: int in _rules.pair_count():
			var pair: Array[int] = _find_pair()
			_rules.flip(pair[0])
			_rules.flip(pair[1])
		assert_true(_rules.is_board_cleared(), "board %d cleared" % board)
		assert_true(_rules.last_board_bonus >= MemoryRules.BOARD_CLEAR_BONUS, "board bonus paid")
		_rules.advance_to_next_board()
	assert_true(_rules.is_round_over(), "clearing the last board ends the round")
	assert_true(_rules.last_finish_bonus > 0, "time left pays a finish bonus")
	assert_eq(_rules.flip(0), MemoryRules.FlipOutcome.IGNORED, "no flips after the round")
	assert_true(_rules.score >= MemoryRules.STAR_THRESHOLDS[2], "perfect instant play earns 3 stars")


func test_time_up_ends_round() -> void:
	_rules.advance_time(MemoryRules.ROUND_SECONDS + 1.0)
	assert_true(_rules.is_time_up())
	assert_true(_rules.is_round_over())
	assert_eq(_rules.flip(0), MemoryRules.FlipOutcome.IGNORED)


# --- Helpers -----------------------------------------------------------------

## Two hidden cards with the same icon.
func _find_pair() -> Array[int]:
	for a: int in _rules.cards.size():
		for b: int in range(a + 1, _rules.cards.size()):
			if _hidden(a) and _hidden(b) and _rules.cards[a] == _rules.cards[b]:
				return [a, b]
	return []


## Two hidden cards with different icons.
func _find_mismatch() -> Array[int]:
	for a: int in _rules.cards.size():
		for b: int in range(a + 1, _rules.cards.size()):
			if _hidden(a) and _hidden(b) and _rules.cards[a] != _rules.cards[b]:
				return [a, b]
	return []


func _first_hidden_except(excluded: Array[int]) -> int:
	for index: int in _rules.cards.size():
		if _hidden(index) and not excluded.has(index):
			return index
	return -1


func _hidden(index: int) -> bool:
	return _rules.states[index] == MemoryRules.CardState.HIDDEN
