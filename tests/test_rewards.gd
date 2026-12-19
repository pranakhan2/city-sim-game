## Smoke tests for star ratings and reward-profile lookups.
extends TestCase

const THRESHOLDS: Array[int] = [0, 500, 1000]


func test_stars_for_score() -> void:
	assert_eq(MinigameResult.stars_for_score(0, THRESHOLDS), 1, "zero still earns one star")
	assert_eq(MinigameResult.stars_for_score(499, THRESHOLDS), 1)
	assert_eq(MinigameResult.stars_for_score(500, THRESHOLDS), 2)
	assert_eq(MinigameResult.stars_for_score(5000, THRESHOLDS), 3)


func test_reward_grows_with_stars() -> void:
	var one: Dictionary = Economy.calculate_reward("default", 1)
	var three: Dictionary = Economy.calculate_reward("default", 3)
	assert_true(one.get("coins", 0) > 0, "one star pays coins")
	assert_true(three.get("coins", 0) > one.get("coins", 0), "three stars pay more")


func test_unknown_profile_falls_back_to_default() -> void:
	assert_eq(Economy.calculate_reward("no_such_profile", 2), Economy.calculate_reward("default", 2))


func test_finished_round_is_paid_out_via_event_bus() -> void:
	var reward: Dictionary = Economy.calculate_reward("default", 3)
	var coins_before: int = GameState.get_resource("coins")
	var result: MinigameResult = MinigameResult.new("test", 999, 3, reward)
	EventBus.minigame_finished.emit("test", result)
	assert_eq(GameState.get_resource("coins"), coins_before + int(reward["coins"]), "coins paid out")
