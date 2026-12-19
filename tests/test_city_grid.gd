## Smoke tests for the node-free city grid rules (city/city_grid.gd):
## placement validity, road connectivity, entrances and pathfinding.
## Uses its own tiny catalogue so balance changes to buildings.json never
## break these tests.
extends TestCase

const GRID_SIZE: Vector2i = Vector2i(10, 10)

const DEFINITIONS: Dictionary = {
	"road": {"id": "road", "category": "road", "footprint": [1, 1], "requires_road": false, "serves": {}},
	"cafe": {"id": "cafe", "category": "shop", "footprint": [2, 1], "requires_road": true, "serves": {"hunger": 40}},
	"diner": {"id": "diner", "category": "shop", "footprint": [1, 1], "requires_road": true, "serves": {"hunger": 60}},
	"tree": {"id": "tree", "category": "decor", "footprint": [1, 1], "requires_road": false, "serves": {}},
}

var _grid: CityGrid


func before_each() -> void:
	_grid = CityGrid.new(GRID_SIZE, DEFINITIONS)


func _add_road_line(from_cell: Vector2i, to_cell: Vector2i) -> void:
	var step: Vector2i = (to_cell - from_cell).sign()
	var cell: Vector2i = from_cell
	_grid.add_building("road", cell)
	while cell != to_cell:
		cell += step
		_grid.add_building("road", cell)


func test_placement_rejects_out_of_bounds_overlap_and_unknown() -> void:
	assert_true(_grid.check_placement("cafe", Vector2i(0, 0), 0).ok, "empty corner is fine")
	assert_false(_grid.check_placement("cafe", Vector2i(9, 0), 0).ok, "2-wide footprint sticks out east")
	assert_true(_grid.check_placement("cafe", Vector2i(9, 0), 1).ok, "rotated it is 1 wide and fits")
	assert_false(_grid.check_placement("cafe", Vector2i(-1, 3), 0).ok, "negative cell")
	assert_false(_grid.check_placement("castle", Vector2i(3, 3), 0).ok, "unknown id")
	_grid.add_building("cafe", Vector2i(4, 4))
	var overlap: CityGrid.PlacementCheck = _grid.check_placement("tree", Vector2i(5, 4), 0)
	assert_false(overlap.ok, "second cell of the cafe is taken")
	assert_eq(overlap.reason, CityGrid.REASON_OCCUPIED, "reason")
	assert_true(_grid.check_placement("cafe", Vector2i(5, 4), 0, Vector2i(4, 4)).ok, "a moving building may overlap itself")


func test_rotation_swaps_footprint() -> void:
	assert_eq(_grid.get_footprint_size("cafe", 0), Vector2i(2, 1), "unrotated")
	assert_eq(_grid.get_footprint_size("cafe", 1), Vector2i(1, 2), "quarter turn")
	assert_eq(_grid.get_footprint_size("cafe", 6), Vector2i(2, 1), "rotation wraps")


func test_remove_frees_cells_and_roads() -> void:
	_grid.add_building("cafe", Vector2i(2, 2))
	_grid.add_building("road", Vector2i(2, 3))
	assert_eq(_grid.get_building_at(Vector2i(3, 2)).get("id"), "cafe", "any covered cell finds the building")
	assert_eq(_grid.remove_building(Vector2i(2, 2)).get("id"), "cafe", "removed record")
	assert_true(_grid.is_cell_free(Vector2i(3, 2)), "cell freed")
	_grid.remove_building(Vector2i(2, 3))
	assert_false(_grid.is_road(Vector2i(2, 3)), "road gone")
	assert_true(_grid.remove_building(Vector2i(7, 7)).is_empty(), "removing nothing returns {}")


func test_road_connectivity_and_entrance_prefers_front() -> void:
	var cafe: Dictionary = _grid.add_building("cafe", Vector2i(3, 3))
	assert_false(_grid.is_connected_to_road(cafe), "no roads yet")
	_grid.add_building("road", Vector2i(2, 3))
	assert_true(_grid.is_connected_to_road(cafe), "a side road counts")
	assert_eq(_grid.get_entrance_cell(cafe), Vector2i(2, 3), "side road is the only entrance")
	_add_road_line(Vector2i(2, 4), Vector2i(5, 4))
	var entrance: Vector2i = _grid.get_entrance_cell(cafe)
	assert_true(entrance == Vector2i(3, 4) or entrance == Vector2i(4, 4), "a front road under the cafe wins, got %s" % entrance)
	assert_true(_grid.is_connected_to_road(_grid.add_building("tree", Vector2i(8, 8))), "decor needs no road")


func test_road_neighbour_mask() -> void:
	_add_road_line(Vector2i(1, 5), Vector2i(3, 5))
	_grid.add_building("road", Vector2i(2, 4))
	var expected: int = CityGrid.ROAD_WEST | CityGrid.ROAD_EAST | CityGrid.ROAD_NORTH
	assert_eq(_grid.get_road_neighbour_mask(Vector2i(2, 5)), expected, "T junction")
	assert_eq(_grid.get_road_neighbour_mask(Vector2i(1, 5)), CityGrid.ROAD_EAST, "dead end")


func test_find_path_follows_roads_only() -> void:
	# An L-shaped road: (0,0)->(5,0) then down to (5,4).
	_add_road_line(Vector2i(0, 0), Vector2i(5, 0))
	_add_road_line(Vector2i(5, 1), Vector2i(5, 4))
	var path: Array[Vector2i] = _grid.find_path(Vector2i(0, 0), Vector2i(5, 4))
	assert_eq(path.size(), 10, "5 east + 4 south + start")
	assert_eq(path[0], Vector2i(0, 0), "starts at from")
	assert_eq(path[path.size() - 1], Vector2i(5, 4), "ends at to")
	for cell: Vector2i in path:
		assert_true(_grid.is_road(cell), "every step is a road: %s" % cell)
	assert_true(_grid.find_path(Vector2i(0, 0), Vector2i(3, 3)).is_empty(), "target is not a road")
	_grid.add_building("road", Vector2i(8, 8))
	assert_true(_grid.find_path(Vector2i(0, 0), Vector2i(8, 8)).is_empty(), "disconnected road")
	_grid.remove_building(Vector2i(5, 2))
	assert_true(_grid.find_path(Vector2i(0, 0), Vector2i(5, 4)).is_empty(), "bulldozed road cuts the route")


func test_buildings_serving_skips_unconnected_and_sorts() -> void:
	_add_road_line(Vector2i(0, 5), Vector2i(9, 5))
	_grid.add_building("cafe", Vector2i(0, 4))
	_grid.add_building("diner", Vector2i(4, 4))
	_grid.add_building("diner", Vector2i(8, 1))
	var serving: Array[Dictionary] = _grid.get_buildings_serving("hunger")
	assert_eq(serving.size(), 2, "the diner away from roads is left out")
	assert_eq(serving[0].get("id"), "diner", "biggest restore first")
	assert_eq(_grid.get_buildings_serving("hunger", false).size(), 3, "all when not filtering")
	assert_true(_grid.get_buildings_serving("energy").is_empty(), "nobody serves energy")
