## Smoke tests for the node-free ambient-life rules: how cars choose their
## way through the road network (city/ambient/road_lanes.gd) and how the
## population scales with the city (city/ambient/ambient_population.gd).
extends TestCase

const GRID_SIZE: Vector2i = Vector2i(10, 10)

## Direction indices (CityGrid.NEIGHBOUR_OFFSETS order).
const NORTH: int = 0
const EAST: int = 1
const SOUTH: int = 2
const WEST: int = 3


## A plus-shaped junction at (5, 5): the north arm runs all the way to the
## district edge at (5, 0); the other arms end in dead ends two cells out.
func _plus_network() -> RoadLanes:
	var cells: Array[Vector2i] = []
	for y: int in range(0, 8):
		cells.append(Vector2i(5, y))
	for x: int in [3, 4, 6, 7]:
		cells.append(Vector2i(x, 5))
	return RoadLanes.new(GRID_SIZE, cells)


func test_dead_end_makes_a_u_turn() -> void:
	var lanes: RoadLanes = _plus_network()
	# (7, 5) is the east arm's end: a car heading east must come back west.
	assert_eq(lanes.get_exit_options(Vector2i(7, 5), EAST), [] as Array[int], "no way on at a dead end")
	assert_eq(lanes.choose_exit(Vector2i(7, 5), EAST, 0.3), WEST, "U-turn")


func test_junction_never_turns_back_and_favours_straight() -> void:
	var lanes: RoadLanes = _plus_network()
	var counts: Dictionary = {}
	for step: int in 100:
		var exit: int = lanes.choose_exit(Vector2i(5, 5), EAST, step / 100.0)
		counts[exit] = int(counts.get(exit, 0)) + 1
	assert_false(counts.has(WEST), "never straight back at a junction")
	assert_true(int(counts.get(EAST, 0)) > int(counts.get(NORTH, 0)), "straight on is favoured")
	assert_true(counts.has(NORTH) and counts.has(SOUTH), "both turns happen")


func test_border_exits_only_where_a_road_runs_into_the_edge() -> void:
	var lanes: RoadLanes = _plus_network()
	assert_true(lanes.is_border_exit(Vector2i(5, 0), NORTH), "the north arm runs into the edge")
	assert_false(lanes.is_border_exit(Vector2i(5, 7), SOUTH), "south arm ends inside the district")
	var along_edge: RoadLanes = RoadLanes.new(GRID_SIZE, [Vector2i(3, 0), Vector2i(4, 0), Vector2i(5, 0)] as Array[Vector2i])
	assert_false(along_edge.is_border_exit(Vector2i(4, 0), NORTH), "a road along the edge doesn't leak traffic")
	assert_eq(lanes.get_border_entries().size(), 1, "one way into town")
	# Leaving town is avoided mid-trip when there is another way...
	var fork: RoadLanes = RoadLanes.new(GRID_SIZE, [Vector2i(5, 0), Vector2i(5, 1), Vector2i(6, 0)] as Array[Vector2i])
	for step: int in 10:
		assert_eq(fork.choose_exit(Vector2i(5, 0), NORTH, step / 10.0, [], [NORTH]), EAST, "avoided: takes the side road")
	# ...and taken once the trip is over.
	assert_eq(fork.choose_exit(Vector2i(5, 0), NORTH, 0.9, [NORTH]), NORTH, "preferred: leaves town")


func test_lanes_keep_to_the_right() -> void:
	var offset: float = 0.4
	# Heading north (-z), the right-hand side is east (+x).
	for point: Vector3 in RoadLanes.lane_path(NORTH, NORTH, offset):
		assert_true(is_equal_approx(point.x, offset), "northbound lane is on the east side")
	var right_turn: PackedVector3Array = RoadLanes.lane_path(NORTH, EAST, offset)
	var left_turn: PackedVector3Array = RoadLanes.lane_path(NORTH, WEST, offset)
	assert_true(RoadLanes.polyline_length(right_turn) < RoadLanes.polyline_length(left_turn), "right turns are tighter")
	assert_eq(RoadLanes.turn_kind(NORTH, EAST), RoadLanes.Turn.RIGHT)
	assert_eq(RoadLanes.turn_kind(NORTH, SOUTH), RoadLanes.Turn.U_TURN)


func test_population_scales_with_the_city() -> void:
	var settings: Dictionary = {"per_road_cell": 0.06, "per_building": 0.25, "per_level": 0.5, "min_road_cells": 4, "max": 18}
	var tiny: float = AmbientPopulation.target(settings, 10, 1, 1)
	assert_true(tiny > 0.0 and tiny < 1.0, "a new town gets less than one car (%s)" % tiny)
	assert_eq(AmbientPopulation.target(settings, 3, 1, 1), 0.0, "too little road: none")
	assert_eq(AmbientPopulation.target(settings, 400, 60, 8), 18.0, "capped at max")
	assert_true(AmbientPopulation.target(settings, 60, 20, 4) > tiny * 10.0, "a grown town is busy")


func test_fractional_population_means_occasional_visitors() -> void:
	assert_true(AmbientPopulation.should_spawn(2, 3.5, 0.99, 1.0, 40.0), "below the whole part: always")
	assert_false(AmbientPopulation.should_spawn(4, 3.5, 0.0, 1.0, 40.0), "at the ceiling: never")
	assert_false(AmbientPopulation.should_spawn(0, 0.5, 0.2, 1.0, 40.0), "a visitor only now and then")
	assert_true(AmbientPopulation.should_spawn(0, 0.5, 0.001, 1.0, 40.0), "but sometimes")
