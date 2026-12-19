## Pure rules for the "Library Memory" mini-game (no nodes).
##
## One round is a single countdown shared by a sequence of boards ("shelves")
## of growing size. The player turns over two cards at a time; equal icons
## stay face up, different icons are turned back down. Clearing a board deals
## the next one; the round ends when the clock runs out or the last board is
## cleared. The scene ([code]memory.gd[/code]) only animates what this class
## decides, so everything here can be smoke-tested headlessly
## ([code]tests/test_memory.gd[/code]).
##
## All balancing numbers are the named constants in the "Tunables" section.
class_name MemoryRules
extends RefCounted

## What a card is currently doing.
enum CardState {
	HIDDEN, ## Face down; can be turned over.
	REVEALED, ## Face up but not matched yet (one of the current guess).
	MATCHED, ## Part of a found pair; stays face up for the rest of the board.
}

## What happened when the player tried to turn a card over.
enum FlipOutcome {
	IGNORED, ## Not allowed (already face up, bad index, round over...).
	FIRST_CARD, ## First card of a guess turned over.
	MATCH, ## Second card matched the first - pair found.
	MISMATCH, ## Second card differs; both wait for [method resolve_mismatch].
}

# --- Tunables ----------------------------------------------------------------

## Length of the whole round (shared by every board), in seconds.
const ROUND_SECONDS: float = 90.0

## Boards dealt in order within one round, as (long side, short side) in
## cards. The scene lays the long side along the wider screen axis.
## Each board must have an even card count and at most [member icon_pool_size] pairs.
const BOARD_SIZES: Array[Vector2i] = [Vector2i(4, 3), Vector2i(4, 4), Vector2i(5, 4)]

## Points for every pair found.
const POINTS_PER_PAIR: int = 100

## Extra points per step of the match streak: the 2nd match in a row earns
## this much on top, the 3rd twice this much, and so on.
const STREAK_BONUS_PER_STEP: int = 25

## Highest streak bonus a single pair can earn.
const MAX_STREAK_BONUS: int = 150

## Flat bonus for clearing a board.
const BOARD_CLEAR_BONUS: int = 150

## "Par" time per pair on a board; clearing faster earns a time bonus.
const PAR_SECONDS_PER_PAIR: float = 4.0

## Bonus per whole second a board is cleared under par.
const UNDER_PAR_BONUS_PER_SECOND: int = 10

## Bonus per whole second left on the clock when the LAST board is cleared.
const FINISH_BONUS_PER_SECOND: int = 20

## Minimum scores for 1, 2 and 3 stars. Calibrated with a simulated player
## taking about a second per card: a forgetful player scores ~1300-2200,
## an average one ~2300 (2 stars) and a sharp one ~2800-3500 (3 stars,
## which roughly means clearing all three shelves).
const STAR_THRESHOLDS: Array[int] = [0, 1500, 2900]

# --- Other constants ---------------------------------------------------------

## Pass to [method start_round] to shuffle with a random seed.
const RANDOM_SEED: int = -1

## Icon count used if the scene does not set [member icon_pool_size].
const DEFAULT_ICON_POOL_SIZE: int = 10

## Number of cards in a pair.
const CARDS_PER_PAIR: int = 2

# --- State -------------------------------------------------------------------

## How many distinct icons exist; each board uses a random subset.
var icon_pool_size: int = DEFAULT_ICON_POOL_SIZE

## Icon id of every card on the current board, by card index.
var cards: Array[int] = []

## [enum CardState] of every card on the current board, by card index.
var states: Array[int] = []

## Index into [constant BOARD_SIZES] of the board in play.
var board_index: int = 0

## Score so far this round.
var score: int = 0

## Matches in a row without a mismatch (0 after a mismatch).
var streak: int = 0

## Longest streak this round.
var best_streak: int = 0

## Pairs found this round across all boards.
var pairs_found: int = 0

## Seconds left on the round clock.
var time_left: float = ROUND_SECONDS

## Seconds spent on the current board (for the under-par bonus).
var board_elapsed: float = 0.0

## Points the most recent match earned for the pair itself.
var last_pair_points: int = 0

## Streak bonus the most recent match earned.
var last_streak_bonus: int = 0

## Bonus earned when the current board was cleared (0 until it is).
var last_board_bonus: int = 0

## Time-left bonus earned for clearing the last board (0 until then).
var last_finish_bonus: int = 0

## Face-up, unmatched cards of the current guess (0, 1 or 2 indices).
var _revealed: Array[int] = []

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


## Resets everything and deals the first board. Pass a fixed
## [param seed_value] for a repeatable deck (tests), or [constant RANDOM_SEED].
func start_round(seed_value: int = RANDOM_SEED) -> void:
	if seed_value == RANDOM_SEED:
		_rng.randomize()
	else:
		_rng.seed = seed_value
	score = 0
	streak = 0
	best_streak = 0
	pairs_found = 0
	time_left = ROUND_SECONDS
	_deal_board(0)


## Deals the next board if there is one. Returns false on the last board.
func advance_to_next_board() -> bool:
	if is_last_board():
		return false
	_deal_board(board_index + 1)
	return true


## Tries to turn card [param index] face up and reports what happened.
## If a mismatched pair is still showing, it is turned back first, so a
## quick third tap is never lost.
func flip(index: int) -> FlipOutcome:
	if is_round_over() or index < 0 or index >= cards.size():
		return FlipOutcome.IGNORED
	if has_pending_mismatch():
		resolve_mismatch()
	if states[index] != CardState.HIDDEN:
		return FlipOutcome.IGNORED
	states[index] = CardState.REVEALED
	_revealed.append(index)
	if _revealed.size() < CARDS_PER_PAIR:
		return FlipOutcome.FIRST_CARD
	if cards[_revealed[0]] == cards[_revealed[1]]:
		_score_match()
		return FlipOutcome.MATCH
	streak = 0
	return FlipOutcome.MISMATCH


## True while two different cards are face up waiting to be turned back.
func has_pending_mismatch() -> bool:
	return _revealed.size() == CARDS_PER_PAIR


## Turns a pending mismatched pair face down. Returns the two card indices
## (empty if nothing was pending) so the scene can animate them.
func resolve_mismatch() -> Array[int]:
	if not has_pending_mismatch():
		return []
	var hidden: Array[int] = _revealed.duplicate()
	for index: int in hidden:
		states[index] = CardState.HIDDEN
	_revealed.clear()
	return hidden


## Runs the round clock forward by [param delta] seconds.
func advance_time(delta: float) -> void:
	if is_round_over():
		return
	time_left = maxf(0.0, time_left - delta)
	board_elapsed += delta


## Size of the current board as (long side, short side).
func board_size() -> Vector2i:
	return BOARD_SIZES[board_index]


## Number of pairs on the current board.
func pair_count() -> int:
	return cards.size() / CARDS_PER_PAIR


## Number of boards in a round.
func board_count() -> int:
	return BOARD_SIZES.size()


## True when the current board is the last one of the round.
func is_last_board() -> bool:
	return board_index >= BOARD_SIZES.size() - 1


## True when every card on the current board is matched.
func is_board_cleared() -> bool:
	return not cards.is_empty() and states.all(func(state: int) -> bool: return state == CardState.MATCHED)


## True when the clock has run out.
func is_time_up() -> bool:
	return time_left <= 0.0


## True when the round is finished: out of time or the last board cleared.
func is_round_over() -> bool:
	return is_time_up() or (is_last_board() and is_board_cleared())


## Streak bonus a match earns when it makes the streak [param streak_length].
static func streak_bonus_for(streak_length: int) -> int:
	return mini((streak_length - 1) * STREAK_BONUS_PER_STEP, MAX_STREAK_BONUS) if streak_length > 1 else 0


## Board-clear bonus for clearing [param pairs] pairs in [param elapsed] seconds.
static func board_bonus_for(pairs: int, elapsed: float) -> int:
	var seconds_under_par: int = maxi(0, floori(pairs * PAR_SECONDS_PER_PAIR - elapsed))
	return BOARD_CLEAR_BONUS + seconds_under_par * UNDER_PAR_BONUS_PER_SECOND


# --- Internals ---------------------------------------------------------------

func _deal_board(index: int) -> void:
	board_index = index
	board_elapsed = 0.0
	last_board_bonus = 0
	last_finish_bonus = 0
	_revealed.clear()
	var size: Vector2i = BOARD_SIZES[index]
	var pairs: int = size.x * size.y / CARDS_PER_PAIR
	assert(size.x * size.y % CARDS_PER_PAIR == 0, "board %s has an odd card count" % size)
	assert(pairs <= icon_pool_size, "board %s needs more icons than exist" % size)
	cards = _build_deck(pairs)
	states.clear()
	states.resize(cards.size())
	states.fill(CardState.HIDDEN)


## A shuffled deck holding exactly two cards of [param pairs] distinct icons.
func _build_deck(pairs: int) -> Array[int]:
	var icons: Array[int] = []
	for icon_id: int in icon_pool_size:
		icons.append(icon_id)
	_shuffle(icons)
	var deck: Array[int] = []
	for icon_id: int in icons.slice(0, pairs):
		for _copy: int in CARDS_PER_PAIR:
			deck.append(icon_id)
	_shuffle(deck)
	return deck


## Fisher-Yates shuffle using our own RNG so seeded decks are repeatable.
func _shuffle(values: Array[int]) -> void:
	for i: int in range(values.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var swap: int = values[i]
		values[i] = values[j]
		values[j] = swap


func _score_match() -> void:
	for index: int in _revealed:
		states[index] = CardState.MATCHED
	_revealed.clear()
	pairs_found += 1
	streak += 1
	best_streak = maxi(best_streak, streak)
	last_pair_points = POINTS_PER_PAIR
	last_streak_bonus = streak_bonus_for(streak)
	score += last_pair_points + last_streak_bonus
	if is_board_cleared():
		last_board_bonus = board_bonus_for(pair_count(), board_elapsed)
		score += last_board_bonus
		if is_last_board():
			last_finish_bonus = ceili(time_left) * FINISH_BONUS_PER_SECOND
			score += last_finish_bonus
