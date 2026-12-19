## Pure rules for the "Tap Rush" example mini-game (no nodes).
##
## Kept separate from the scene so the rules can be tested headlessly - the
## pattern every real mini-game should follow (see docs/ARCHITECTURE.md).
class_name TapRushRules
extends RefCounted

## Length of one round in seconds.
const ROUND_SECONDS: float = 10.0

## Points per tap.
const POINTS_PER_TAP: int = 10

## Score so far this round.
var score: int = 0

## Seconds left in the round.
var time_left: float = ROUND_SECONDS


## Resets to the start of a round.
func reset() -> void:
	score = 0
	time_left = ROUND_SECONDS


## Registers one tap (ignored once time is up).
func register_tap() -> void:
	if not is_over():
		score += POINTS_PER_TAP


## Advances the clock by [param delta] seconds.
func advance(delta: float) -> void:
	time_left = maxf(0.0, time_left - delta)


## True when the round's time has run out.
func is_over() -> bool:
	return time_left <= 0.0
