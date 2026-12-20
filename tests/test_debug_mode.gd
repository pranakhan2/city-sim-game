## Smoke tests for debug mode's node-free parts: the section registry, the
## preset test saves, the debug cheats and the "win with N stars" score.
extends TestCase


func after_each() -> void:
	DebugCheats.reset()


func test_registry_orders_sections_and_replaces_entries() -> void:
	var registry: DebugRegistry = DebugRegistry.new()
	var calls: Array[int] = [0]
	registry.register_action("Later", "Go", func() -> void: calls[0] += 1)
	registry.register_section("First", Callable(), 5)
	registry.register_toggle("First", "Flag", func() -> bool: return true, func(_on: bool) -> void: pass)
	registry.register_action("Later", "Go", func() -> void: calls[0] += 10)
	var titles: Array[String] = []
	for section: DebugRegistry.Section in registry.get_sections():
		titles.append(section.title)
	assert_eq(titles, ["First", "Later"] as Array[String], "lower order first")
	var later: DebugRegistry.Section = registry.get_section("Later")
	assert_eq(later.entries.size(), 1, "same label replaces the entry")
	later.entries[0].callable.call()
	assert_eq(calls[0], 10, "the replacement runs")
	registry.register_section("Hidden", Callable(), 1, func() -> bool: return false)
	assert_eq(registry.get_visible_sections().size(), 2, "visible_when hides a section")
	registry.unregister_section("Later")
	assert_true(registry.get_section("Later") == null, "unregister removes it")


func test_presets_load_cleanly() -> void:
	for preset_id: String in DebugPresets.get_preset_ids():
		var payload: Dictionary = DebugPresets.build_save_payload(preset_id)
		var round_trip: Variant = JSON.parse_string(JSON.stringify(payload))
		assert_true(round_trip is Dictionary, "%s survives JSON" % preset_id)
		GameState.load_from_save_dict(round_trip["state"])
		var expected_level: int = int(DebugPresets.LEVELS.get(preset_id, 1))
		assert_eq(GameState.city_level, expected_level, "%s level" % preset_id)
		if preset_id == DebugPresets.FRESH:
			assert_eq(GameState.buildings.size(), 0, "fresh game starts empty")
			continue
		assert_true(_count(DebugPresets.HOUSE_ID) == 1, "%s has the family house" % preset_id)
		assert_true(_count(DebugPresets.ROAD_ID) > 0, "%s has roads" % preset_id)
		_assert_layout_valid(preset_id)
	var big: Dictionary = DebugPresets.build_state(DebugPresets.BIG_CITY)
	assert_true(big["buildings"].size() > 60, "big city is filled (%d records)" % big["buildings"].size())


func test_free_costs_cheat_spends_nothing() -> void:
	var coins: int = GameState.get_resource("coins")
	var too_dear: Dictionary = {"coins": coins + 1000}
	assert_false(Economy.can_afford(too_dear), "normally unaffordable")
	DebugCheats.free_costs = true
	assert_true(Economy.spend(too_dear), "free costs: spend succeeds")
	assert_eq(GameState.get_resource("coins"), coins, "and takes nothing")
	DebugCheats.unlock_everything = true
	assert_true(HomeStore.is_unlocked(_highest_level_furniture()), "unlock everything opens furniture")


func test_score_for_stars_earns_exactly_that_rating() -> void:
	for definition: Dictionary in GameData.get_minigames():
		var game: MinigameBase = (load(String(definition["scene"])) as PackedScene).instantiate()
		var thresholds: Array[int] = game.get_star_thresholds()
		game.free()
		for stars: int in [1, 2, 3]:
			var score: int = DebugMinigameSection.score_for_stars(thresholds, stars)
			assert_eq(MinigameResult.stars_for_score(score, thresholds), stars,
				"%s %d stars (score %d of %s)" % [definition["id"], stars, score, str(thresholds)])
	assert_eq(DebugMinigameSection.score_for_stars([50, 100, 200] as Array[int], 1), 50, "1 star keeps the first threshold")


## Replays the saved buildings onto an empty grid: every one must fit.
func _assert_layout_valid(preset_id: String) -> void:
	var definitions: Dictionary = {}
	for definition: Dictionary in GameData.get_buildings():
		definitions[definition["id"]] = definition
	var raw: Array = GameData.get_table("city")["district_size"]
	var grid: CityGrid = CityGrid.new(Vector2i(int(raw[0]), int(raw[1])), definitions)
	for building: Dictionary in GameState.buildings:
		var check: CityGrid.PlacementCheck = grid.check_placement(building["id"], building["cell"], building["rotation"])
		assert_true(check.ok, "%s: %s at %s fits (%s)" % [preset_id, building["id"], str(building["cell"]), check.reason])
		grid.add_building(building["id"], building["cell"], building["rotation"])
	for building: Dictionary in grid.get_buildings():
		if grid.needs_road(building):
			assert_true(grid.is_connected_to_road(building), "%s: %s at %s reaches a road" % [preset_id, building["id"], str(building["cell"])])


func _count(building_id: String) -> int:
	var count: int = 0
	for building: Dictionary in GameState.buildings:
		if building["id"] == building_id:
			count += 1
	return count


func _highest_level_furniture() -> String:
	var best_id: String = ""
	var best_level: int = 0
	for item: Variant in GameData.get_table("furniture").get("items", []):
		if int(item.get("unlock_level", 1)) > best_level:
			best_level = int(item.get("unlock_level", 1))
			best_id = String(item.get("id", ""))
	return best_id
