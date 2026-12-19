## Score, moves and combo rules for one round of "Café Match" (no nodes).
##
## [Match3Board] says what was cleared; this class turns that into points
## and keeps track of how many swaps are left. The scene shows its values.
class_name Match3Round
extends RefCounted

## Points earned so far this round.
var score: int = 0

## Swaps the player still has.
var moves_left: int = Match3Tuning.MOVES_PER_ROUND


## Resets to the start of a round.
func start() -> void:
	score = 0
	moves_left = Match3Tuning.MOVES_PER_ROUND


## Spends one swap (only valid swaps cost a move).
func use_move() -> void:
	moves_left = maxi(0, moves_left - 1)


## True once every move has been used.
func is_over() -> bool:
	return moves_left <= 0


## Multiplier for the [param cascade_index]-th clear of one move
## (0 = the clear the player made directly, 1 = the first chain reaction...).
static func combo_multiplier(cascade_index: int) -> int:
	var multiplier: int = 1 + cascade_index * Match3Tuning.COMBO_MULTIPLIER_STEP
	return mini(multiplier, Match3Tuning.MAX_COMBO_MULTIPLIER)


## Points for one [param step] at [param cascade_index], without adding them.
static func points_for_step(step: Match3Board.StepResult, cascade_index: int) -> int:
	var base: int = step.cleared.size() * Match3Tuning.POINTS_PER_PIECE
	for created: Dictionary in step.created:
		base += int(Match3Tuning.SPECIAL_CREATION_BONUS.get(created["special"], 0))
	for activation: Dictionary in step.activations:
		base += int(Match3Tuning.SPECIAL_ACTIVATION_BONUS.get(activation["special"], 0))
	return base * combo_multiplier(cascade_index)


## Scores [param step], adds it to [member score] and returns the points.
func score_step(step: Match3Board.StepResult, cascade_index: int) -> int:
	var points: int = points_for_step(step, cascade_index)
	score += points
	return points
