## Smoke tests for SaveManager: round trip, missing file and corrupt file.
## The runner points SaveManager at a scratch file, so real saves are safe.
extends TestCase


func before_each() -> void:
	SaveManager.delete_save()


func test_round_trip_restores_state() -> void:
	Economy.grant({"coins": 123, "xp": 260})
	GameState.add_building("cafe", Vector2i(3, -4), 1)
	var family: Array[Dictionary] = [{"id": "mum", "needs": {"hunger": 50.0}}]
	GameState.set_family(family)
	GameState.set_system_data("home", {"sofa": true})
	var expected: Dictionary = GameState.to_save_dict()
	assert_true(SaveManager.save_game(), "save succeeds")

	GameState.reset_to_new_game()
	assert_true(SaveManager.load_game(), "load succeeds")
	assert_eq(GameState.to_save_dict(), expected, "state after load")
	assert_eq(GameState.get_building_at(Vector2i(3, -4)).get("id"), "cafe", "building cell is a Vector2i again")
	assert_eq(GameState.city_level, 3, "level recomputed from xp")


func test_missing_save_loads_nothing() -> void:
	assert_false(SaveManager.has_save(), "no save present")
	assert_false(SaveManager.load_game(), "load reports no save")


func test_corrupt_save_is_quarantined_and_game_starts_fresh() -> void:
	var file: FileAccess = FileAccess.open(SaveManager.save_path, FileAccess.WRITE)
	file.store_string("{ this is not json")
	file.close()
	Economy.grant({"coins": 999})
	assert_false(SaveManager.load_game(), "corrupt save does not load")
	assert_false(SaveManager.has_save(), "corrupt file moved aside")
	assert_eq(GameState.get_resource("coins"), GameData.get_starting_resources()["coins"], "fresh purse")
	DirAccess.remove_absolute(SaveManager.save_path.get_basename() + ".corrupt.json")
