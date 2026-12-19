## The outcome of one mini-game round.
##
## Built by [method MinigameBase.finish] and passed along
## [signal EventBus.minigame_finished]. Economy grants [member rewards].
## Pure data plus the star-rating rule, so it is easy to test headlessly.
class_name MinigameResult
extends RefCounted

## Lowest rating a finished round can get - the game has no failure states.
const MIN_STARS: int = 1

## Highest rating a round can get.
const MAX_STARS: int = 3

## Id of the mini-game that produced this result ("" when run stand-alone and unregistered).
var minigame_id: String = ""

## Final score of the round.
var score: int = 0

## Star rating 1..3 derived from [member score] and the game's thresholds.
var stars: int = MIN_STARS

## What the round pays out: resource id (or "xp") -> amount.
var rewards: Dictionary = {}


## Creates a result. Usually you call [method MinigameBase.finish] instead.
func _init(p_minigame_id: String = "", p_score: int = 0, p_stars: int = MIN_STARS, p_rewards: Dictionary = {}) -> void:
	minigame_id = p_minigame_id
	score = p_score
	stars = clampi(p_stars, MIN_STARS, MAX_STARS)
	rewards = p_rewards


## Star rating for [param score]: one star for finishing, plus one for every
## threshold reached after the first. [param thresholds] lists the minimum
## score for 1, 2 and 3 stars in ascending order, e.g. [0, 500, 1000].
## The first threshold is not required for 1 star (no failure states) but is
## kept so designers can read the full scale in one place.
static func stars_for_score(score: int, thresholds: Array[int]) -> int:
	var earned: int = MIN_STARS
	for star_index: int in range(1, mini(thresholds.size(), MAX_STARS)):
		if score >= thresholds[star_index]:
			earned = star_index + 1
	return earned
