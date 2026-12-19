## Smoke tests for Economy spend/grant and the starting purse.
extends TestCase


func test_new_game_starts_with_purse_from_data() -> void:
	var expected: Dictionary = GameData.get_starting_resources()
	assert_false(expected.is_empty(), "resources.json defines a starting purse")
	for resource_id: String in expected:
		assert_eq(GameState.get_resource(resource_id), expected[resource_id], resource_id)


func test_spend_deducts_when_affordable() -> void:
	var coins_before: int = GameState.get_resource("coins")
	assert_true(Economy.spend({"coins": 100}), "spend succeeds")
	assert_eq(GameState.get_resource("coins"), coins_before - 100, "coins after spend")


func test_spend_refuses_when_unaffordable_and_changes_nothing() -> void:
	var coins_before: int = GameState.get_resource("coins")
	var materials_before: int = GameState.get_resource("materials")
	assert_false(Economy.spend({"coins": 1, "materials": materials_before + 1}), "spend fails")
	assert_eq(GameState.get_resource("coins"), coins_before, "coins untouched")
	assert_eq(GameState.get_resource("materials"), materials_before, "materials untouched")


func test_grant_adds_resources_and_xp() -> void:
	var supplies_before: int = GameState.get_resource("supplies")
	Economy.grant({"supplies": 7, "xp": 100})
	assert_eq(GameState.get_resource("supplies"), supplies_before + 7, "supplies after grant")
	assert_eq(GameState.city_xp, 100, "xp after grant")
	assert_eq(GameState.city_level, 2, "100 xp reaches level 2 per levels.json")


func test_free_version_caps_level_until_unlocked() -> void:
	Economy.grant({"xp": 100000})
	assert_eq(GameState.city_level, GameData.get_free_level_cap(), "capped while free")
	GameState.set_full_game_unlocked(true)
	assert_eq(GameState.city_level, GameData.get_max_level(), "uncapped after unlock")
