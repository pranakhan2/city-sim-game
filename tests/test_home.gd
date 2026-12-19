## Smoke tests for the home's node-free rules: furniture placement
## (HomeLayout), how furniture becomes the house's restore amounts with
## diminishing returns and caps (HomeComfort), the starter set for saves
## without home data, and the home data's save round trip.
## Uses small hand-written tables so tuning data/ never breaks the tests.
extends TestCase

const ROOM: Vector2i = Vector2i(6, 4)

const DEFINITIONS: Dictionary = {
	"bed": {"id": "bed", "footprint": [1, 2], "boosts": {"energy": 20, "comfort": 4}},
	"sofa": {"id": "sofa", "footprint": [2, 1], "boosts": {"comfort": 16, "social": 6}},
	"lamp": {"id": "lamp", "footprint": [1, 1], "boosts": {"comfort": 4}},
}

const RULES: Dictionary = {
	"base_serves": {"energy": 10, "comfort": 5},
	"caps": {"energy": 40, "comfort": 20, "social": 25},
	"diminishing_factor": 0.5,
	"rating_labels": [{"min": 0.0, "name": "None"}, {"min": 0.5, "name": "Good"}],
}

const NEEDS: Array[String] = ["energy", "comfort", "social"]

const STARTER: Array = [
	{"id": "bed", "cell": [0, 0], "rotation": 0},
	{"id": "lamp", "cell": [1, 0], "rotation": 0},
]


func test_placement_checks_bounds_overlap_and_rotation() -> void:
	var layout: HomeLayout = HomeLayout.new(ROOM, DEFINITIONS)
	assert_true(layout.check_placement("sofa", Vector2i(0, 0), 0).ok, "fits in a corner")
	assert_false(layout.check_placement("sofa", Vector2i(5, 0), 0).ok, "2 wide at the last column sticks out")
	assert_true(layout.check_placement("sofa", Vector2i(5, 0), 1).ok, "turned it is 1 wide and fits")
	assert_false(layout.check_placement("piano", Vector2i(0, 0), 0).ok, "unknown item refused")
	layout.add("sofa", Vector2i(0, 0), 0)
	assert_false(layout.check_placement("lamp", Vector2i(1, 0), 0).ok, "overlap refused")
	assert_eq(layout.check_placement("lamp", Vector2i(1, 0), 0).reason, HomeLayout.REASON_OCCUPIED, "overlap reason")
	assert_true(layout.check_placement("sofa", Vector2i(1, 0), 0, Vector2i(0, 0)).ok, "a moved item may overlap its old spot")
	assert_true(layout.move(Vector2i(0, 0), Vector2i(2, 2), 1), "move succeeds")
	assert_eq(layout.get_item_at(Vector2i(2, 3)).get("id"), "sofa", "turned sofa covers the cell below")
	assert_false(layout.move(Vector2i(2, 2), Vector2i(5, 3), 1), "a move off the floor is refused")
	assert_eq(layout.remove(Vector2i(2, 2)).get("id"), "sofa", "remove returns the record")
	assert_true(layout.get_items().is_empty(), "room empty again")


func test_comfort_uses_base_diminishing_returns_and_caps() -> void:
	var comfort: HomeComfort = HomeComfort.new(RULES, DEFINITIONS, NEEDS)
	assert_eq(comfort.compute_serves([]), {"energy": 10, "comfort": 5}, "empty home gives the base")
	assert_eq(comfort.compute_need(["bed"], "energy"), 30, "base + bed")
	# Two beds: 10 + 20 + 20 * 0.5 = 40 (exactly the cap).
	assert_eq(comfort.compute_need(["bed", "bed"], "energy"), 40, "second bed counts half")
	assert_eq(comfort.compute_need(["bed", "bed", "bed"], "energy"), 40, "capped")
	# Comfort: sofa 16 first, then lamp 4 x0.5, bed 4 x0.25 -> 5 + 16 + 2 + 1 = 24 -> cap 20.
	assert_eq(comfort.compute_need(["lamp", "bed", "sofa"], "comfort"), 20, "biggest first, then capped")
	assert_eq(comfort.compute_need(["lamp"], "comfort"), 9, "base + lamp")
	assert_eq(comfort.preview_add(["lamp"], "sofa"), {"comfort": 11, "social": 6}, "preview counts the sofa first and the lamp at half")
	assert_eq(comfort.preview_remove(["bed"], "bed"), {"energy": -20, "comfort": -4}, "selling previews a loss")
	assert_eq(comfort.get_rating_label(comfort.get_rating("energy", 30)), "Good", "30 of 40 is good")
	assert_eq(comfort.get_rating_label(comfort.get_rating("energy", 10)), "None", "10 of 40 is not")


func test_missing_home_data_gives_the_starter_set() -> void:
	var layout: HomeLayout = HomeLayout.from_save_data({}, ROOM, DEFINITIONS, STARTER)
	assert_eq(layout.get_item_ids(), ["bed", "lamp"] as Array[String], "starter items placed")
	var emptied: HomeLayout = HomeLayout.from_save_data({"furniture": []}, ROOM, DEFINITIONS, STARTER)
	assert_true(emptied.get_items().is_empty(), "a player who sold everything keeps an empty room")


func test_home_data_survives_a_save_round_trip() -> void:
	var layout: HomeLayout = HomeLayout.new(ROOM, DEFINITIONS)
	layout.add("sofa", Vector2i(3, 2), 1)
	layout.add("bed", Vector2i(0, 0), 0)
	GameState.set_system_data(HomeStore.SYSTEM_KEY, layout.to_save_data())
	assert_true(SaveManager.save_game(), "save succeeds")
	GameState.reset_to_new_game()
	assert_true(GameState.get_system_data(HomeStore.SYSTEM_KEY).is_empty(), "new game has no home data")
	assert_true(SaveManager.load_game(), "load succeeds")
	var loaded: HomeLayout = HomeLayout.from_save_data(GameState.get_system_data(HomeStore.SYSTEM_KEY), ROOM, DEFINITIONS, STARTER)
	assert_eq(loaded.get_items(), layout.get_items(), "same furniture, cells and rotations")
	SaveManager.delete_save()
