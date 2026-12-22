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


func test_dead_end_only_leads_back_when_asked() -> void:
	var lanes: RoadLanes = _plus_network()
	# (7, 5) is the east arm's end: a car heading east can only come back west.
	var at_end: Vector3i = RoadLanes.state(Vector2i(7, 5), EAST)
	assert_true(lanes.is_dead_end(Vector2i(7, 5)))
	assert_eq(lanes.get_next_states(at_end, false), [] as Array[Vector3i], "no way on at a dead end")
	assert_eq(lanes.get_next_states(at_end, true), [RoadLanes.state(Vector2i(6, 5), WEST)] as Array[Vector3i], "a three-point turn")


func test_junction_never_turns_back() -> void:
	var lanes: RoadLanes = _plus_network()
	var exits: Array[int] = lanes.get_exit_options(Vector2i(5, 5), EAST)
	assert_false(exits.has(WEST), "never straight back at a junction")
	assert_true(exits.has(NORTH) and exits.has(EAST) and exits.has(SOUTH), "every other way")


func test_ways_out_of_town_only_where_a_road_runs_into_the_edge() -> void:
	var lanes: RoadLanes = _plus_network()
	assert_true(lanes.is_border_exit(Vector2i(5, 0), NORTH), "the north arm runs into the edge")
	assert_true(lanes.is_straight(Vector2i(5, 0)), "and simply carries on there: not a dead end")
	assert_false(lanes.is_border_exit(Vector2i(5, 7), SOUTH), "south arm ends inside the district")
	var along_edge: RoadLanes = RoadLanes.new(GRID_SIZE, [Vector2i(3, 0), Vector2i(4, 0), Vector2i(5, 0)] as Array[Vector2i])
	assert_false(along_edge.is_border_exit(Vector2i(4, 0), NORTH), "a road along the edge doesn't leak traffic")
	assert_eq(lanes.get_border_exits().size(), 1, "one way out of town")


func test_finds_the_way() -> void:
	var lanes: RoadLanes = _plus_network()
	var out: Vector3i = RoadLanes.state(Vector2i(5, -1), NORTH)
	var way: Array[Vector3i] = RoadLanes.trace(lanes.explore(RoadLanes.state(Vector2i(4, 5), EAST), false), out)
	assert_eq(way.size(), 8, "along the west arm, left at the junction, out of town")
	assert_eq(way[2], RoadLanes.state(Vector2i(5, 4), NORTH), "turns left")
	assert_true(lanes.get_endless_states().is_empty(), "no loops here")
	var square: Array[Vector2i] = []
	for step: int in 3:
		square.append_array([Vector2i(2 + step, 2), Vector2i(5, 2 + step), Vector2i(3 + step, 5), Vector2i(2, 3 + step)])
	assert_eq(RoadLanes.new(GRID_SIZE, square).get_endless_states().size(), 24, "round the block, either way")


func test_directions() -> void:
	assert_eq(RoadLanes.right_of(NORTH), Vector2(1, 0), "heading north, right is east")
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


func test_parked_cars_leave_bays_free() -> void:
	var settings: Dictionary = {"parked_share": 0.5, "max_parked": 6}
	assert_eq(AmbientPopulation.parked_target(settings, 0), 0, "no bays, no parked cars")
	assert_eq(AmbientPopulation.parked_target(settings, 1), 1, "a lone bay has a car")
	assert_eq(AmbientPopulation.parked_target(settings, 40), 6, "capped")
