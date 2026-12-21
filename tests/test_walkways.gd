## Smoke tests for the node-free pavement network (city/walkways.gd,
## city/walk_route.gd): people stay on the pavement and step into the
## carriageway only on a zebra crossing - on straights, corners, T and
## cross junctions, dead ends and a lone road cell - and the right-of-way
## signals between walkers and cars. Uses its own tiny catalogue.
extends TestCase

const GRID_SIZE: Vector2i = Vector2i(12, 12)

const DEFINITIONS: Dictionary = {
	"road": {"id": "road", "category": "road", "footprint": [1, 1], "style": "road"},
	"shop": {"id": "shop", "category": "shop", "footprint": [1, 1], "requires_road": true, "style": "shop"},
}

## Rotations: door south (+y) / north (-y) / east (+x).
const DOOR_SOUTH: int = 0
const DOOR_EAST: int = 1
const DOOR_NORTH: int = 2

## Distance between samples when checking a walk (world units).
const SAMPLE_STEP: float = 0.04

var _grid: CityGrid


func before_each() -> void:
	_grid = CityGrid.new(GRID_SIZE, DEFINITIONS)


func _roads(from_cell: Vector2i, to_cell: Vector2i) -> void:
	var step: Vector2i = (to_cell - from_cell).sign()
	var cell: Vector2i = from_cell
	_grid.add_building("road", cell)
	while cell != to_cell:
		cell += step
		_grid.add_building("road", cell)


func _door(walkways: Walkways, building: Dictionary) -> Vector3:
	var door: Vector2 = _grid.get_door_position(building)
	var point: Vector2 = (door - Vector2(GRID_SIZE) / 2.0) * PlaceholderArt.CELL_SIZE
	return Vector3(point.x, 0.0, point.y)


## Walks [param route] in small steps: every sample in the carriageway must
## be on a crossing leg, inside that crossing's zebra. Returns the number
## of crossing legs used.
func _check_route(walkways: Walkways, route: WalkRoute, label: String) -> int:
	assert_true(route.is_valid(), label + ": a way was found")
	var crossings_used: Dictionary = {}
	for index: int in range(1, route.points.size()):
		var a: Vector3 = route.points[index - 1]
		var b: Vector3 = route.points[index]
		var crossing: int = route.crossings[index]
		if crossing >= 0:
			crossings_used[crossing] = true
		var steps: int = maxi(1, ceili(a.distance_to(b) / SAMPLE_STEP))
		for step: int in steps + 1:
			var point: Vector3 = a.lerp(b, float(step) / steps)
			var flat: Vector2 = Vector2(point.x, point.z)
			if not walkways.is_in_carriageway(flat):
				continue
			if crossing < 0:
				failures.append("%s: leg %d walks in the carriageway at %s" % [label, index, flat])
				return crossings_used.size()
			if walkways.crossing_at(flat) != crossing:
				failures.append("%s: crossing leg %d leaves its zebra at %s" % [label, index, flat])
				return crossings_used.size()
	return crossings_used.size()


func test_straight_road_crosses_at_a_mid_block_zebra_by_the_entrance() -> void:
	_roads(Vector2i(1, 5), Vector2i(10, 5))
	var north: Dictionary = _grid.add_building("shop", Vector2i(5, 4), DOOR_SOUTH)
	var south: Dictionary = _grid.add_building("shop", Vector2i(5, 6), DOOR_NORTH)
	var walkways: Walkways = Walkways.new(_grid)
	assert_true(walkways.has_mid_crossing(Vector2i(5, 5)), "a zebra right at the shared entrance")
	var route: WalkRoute = walkways.route_to_point(_door(walkways, north), _door(walkways, south))
	assert_eq(_check_route(walkways, route, "across the street"), 1, "crosses exactly once")
	# Same side: never crosses.
	var neighbour: Dictionary = _grid.add_building("shop", Vector2i(8, 4), DOOR_SOUTH)
	walkways = Walkways.new(_grid)
	route = walkways.route_to_point(_door(walkways, north), _door(walkways, neighbour))
	assert_eq(_check_route(walkways, route, "same side"), 0, "stays on its own pavement")


func test_corner_keeps_to_the_pavement_inside_and_outside() -> void:
	_roads(Vector2i(2, 2), Vector2i(2, 7))
	_roads(Vector2i(3, 7), Vector2i(8, 7))
	var inside: Dictionary = _grid.add_building("shop", Vector2i(3, 6), DOOR_SOUTH)
	var outside: Dictionary = _grid.add_building("shop", Vector2i(1, 7), DOOR_EAST)
	var far_inside: Dictionary = _grid.add_building("shop", Vector2i(3, 3), DOOR_SOUTH + 3)
	var walkways: Walkways = Walkways.new(_grid)
	assert_eq(walkways.get_mask(Vector2i(2, 7)), CityGrid.ROAD_NORTH | CityGrid.ROAD_EAST, "a corner piece")
	_check_route(walkways, walkways.route_to_point(_door(walkways, inside), _door(walkways, far_inside)), "round the inside of the bend")
	_check_route(walkways, walkways.route_to_point(_door(walkways, outside), _door(walkways, inside)), "outside to inside")


func test_t_and_cross_junctions_have_zebras_on_every_arm() -> void:
	_roads(Vector2i(1, 5), Vector2i(10, 5))
	_roads(Vector2i(5, 1), Vector2i(5, 4))
	_roads(Vector2i(8, 6), Vector2i(8, 9))
	_roads(Vector2i(8, 1), Vector2i(8, 4))
	var walkways: Walkways = Walkways.new(_grid)
	assert_eq(walkways.get_cell_crossings(Vector2i(5, 5)).size(), 3, "T junction: three arms")
	assert_eq(walkways.get_cell_crossings(Vector2i(8, 5)).size(), 4, "cross junction: four arms")
	assert_eq(walkways.get_cell_crossings(Vector2i(3, 5)).size(), 0, "plain road: none")
	var a: Dictionary = _grid.add_building("shop", Vector2i(4, 4), DOOR_SOUTH)
	var b: Dictionary = _grid.add_building("shop", Vector2i(9, 6), DOOR_NORTH + 1)
	var c: Dictionary = _grid.add_building("shop", Vector2i(9, 3), DOOR_SOUTH + 3)
	walkways = Walkways.new(_grid)
	var used: int = _check_route(walkways, walkways.route_to_point(_door(walkways, a), _door(walkways, b)), "through both junctions")
	assert_true(used >= 1, "had to cross somewhere")
	_check_route(walkways, walkways.route_to_point(_door(walkways, b), _door(walkways, c)), "across the cross junction")
	_check_route(walkways, walkways.route_to_cell(_door(walkways, a), Vector2i(5, 1)), "a stroll up the side road")


func test_dead_end_and_lone_cell_walk_round_the_end() -> void:
	_roads(Vector2i(1, 5), Vector2i(3, 5))
	var north: Dictionary = _grid.add_building("shop", Vector2i(2, 4), DOOR_SOUTH)
	var south: Dictionary = _grid.add_building("shop", Vector2i(2, 6), DOOR_NORTH)
	var walkways: Walkways = Walkways.new(_grid)
	assert_eq(walkways.get_crossing_count(), 0, "short dead-end road: no zebra needed")
	assert_eq(_check_route(walkways, walkways.route_to_point(_door(walkways, north), _door(walkways, south)), "round the dead end"), 0)
	var lone: CityGrid = CityGrid.new(GRID_SIZE, DEFINITIONS)
	lone.add_building("road", Vector2i(6, 6))
	var top: Dictionary = lone.add_building("shop", Vector2i(6, 5), DOOR_SOUTH)
	var bottom: Dictionary = lone.add_building("shop", Vector2i(6, 7), DOOR_NORTH)
	_grid = lone
	walkways = Walkways.new(lone)
	assert_eq(_check_route(walkways, walkways.route_to_point(_door(walkways, top), _door(walkways, bottom)), "round a lone road cell"), 0)


func test_opposite_walkers_pass_on_different_lines() -> void:
	_roads(Vector2i(1, 5), Vector2i(10, 5))
	var west: Dictionary = _grid.add_building("shop", Vector2i(2, 4), DOOR_SOUTH)
	var east: Dictionary = _grid.add_building("shop", Vector2i(9, 4), DOOR_SOUTH)
	var walkways: Walkways = Walkways.new(_grid)
	var going: WalkRoute = walkways.route_to_point(_door(walkways, west), _door(walkways, east))
	var coming: WalkRoute = walkways.route_to_point(_door(walkways, east), _door(walkways, west))
	var going_z: float = going.points[going.points.size() / 2].z
	var coming_z: float = coming.points[coming.points.size() / 2].z
	assert_true(absf(going_z - coming_z) > walkways.get_value("pass_offset") * 0.5, "keep apart when passing (%s vs %s)" % [going_z, coming_z])


func test_kerb_manners() -> void:
	_roads(Vector2i(1, 5), Vector2i(10, 5))
	var north: Dictionary = _grid.add_building("shop", Vector2i(5, 4), DOOR_SOUTH)
	var south: Dictionary = _grid.add_building("shop", Vector2i(5, 6), DOOR_NORTH)
	var walkways: Walkways = Walkways.new(_grid)
	var route: WalkRoute = walkways.route_to_point(_door(walkways, north), _door(walkways, south))
	var crossing: int = walkways.get_cell_crossings(Vector2i(5, 5))[0]
	var position: Vector3 = route.points[0]
	var frame: int = 100
	# A car that can no longer stop: walk up to the kerb and wait there.
	for _step: int in 60:
		frame += 1
		walkways.mark_car_committed(crossing, frame)
		position = route.advance(position, 0.05, 0.05, walkways, frame)
	assert_true(route.waiting, "waits at the kerb")
	assert_false(walkways.is_in_carriageway(Vector2(position.x, position.z)), "waiting on the pavement")
	assert_true(walkways.is_approached(crossing, frame), "cars can see someone wants to cross")
	# The car has gone: cross, claiming the zebra while on it.
	var seen_on: bool = false
	for _step: int in 80:
		frame += 1
		position = route.advance(position, 0.05, 0.05, walkways, frame)
		seen_on = seen_on or walkways.is_occupied(crossing, frame)
	assert_true(seen_on, "on the zebra, cars must stop")
	assert_true(route.is_finished(), "reached the far door")
