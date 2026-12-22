## Smoke tests for how ambient cars drive, arrive and leave
## (city/ambient/): they never turn on the spot, slide, jump, change size,
## drive over the pavement or appear / vanish in view. First seen going
## wrong by a human on an iPad while every counter was green, so these look
## at what is drawn. Longer runs: tools/traffic_sweep.sh.
extends TestCase

const STEP_SECONDS: float = 1.0 / 60.0


func _run_map(map_name: String, steps: int, driving: int, parked: int, view: Rect2 = Rect2(0, 0, 0, 0), delta: float = STEP_SECONDS) -> TrafficProbe:
	var probe: TrafficProbe = TrafficProbe.new(TrafficMaps.build(map_name), GameData.get_table("ambient")["cars"], 7, view)
	probe.run(steps, delta, driving, parked)
	for problem: String in probe.problems:
		failures.append("%s: %s" % [map_name, problem])
	return probe


func test_shapes_join_smoothly() -> void:
	var path: DrivePath = DrivePath.new()
	# East, right, right again, left, then turn round at the end.
	var way: Array = [[1, 1], [1, 2], [2, 3], [3, 2], [2, 0]]
	var cell: Vector2i = Vector2i.ZERO
	for turn: Array in way:
		var kind: DrivePath.Piece = DrivePath.Piece.STRAIGHT if turn[0] == turn[1] else DrivePath.Piece.TURN
		if turn[1] == RoadLanes.reverse(turn[0]):
			kind = DrivePath.Piece.TURN_ROUND
		path.append(kind, cell, Vector2(cell) * PlaceholderArt.CELL_SIZE, turn[0], turn[1], 0.28, 2.4, 1.6)
		cell += CityGrid.NEIGHBOUR_OFFSETS[turn[1]]
	path.finish(2.5, true)
	for index: int in range(1, path.points.size()):
		var step: float = path.distances[index] - path.distances[index - 1]
		assert_true(step < 0.4, "no gap between pieces (%.2f)" % step)
		assert_true(absf(path.headings[index] - path.headings[index - 1]) < step * TrafficProbe.MAX_TURN_PER_UNIT + 0.001,
			"heading changes gradually, never by a full turn (sample %d)" % index)
	assert_eq(path.gear_changes.size(), 2, "a three-point turn backs up once")
	assert_true(path.speed_limit_at(path.length()) < 0.01, "stops at the end")


func test_shapes_are_not_changed_by_using_them() -> void:
	# The bug behind cars hopping back and swivelling round in their lane:
	# pulling out of a kerb reversed the lane shape every other car shared.
	var lengths: Array[float] = []
	for _time: int in 3:
		var path: DrivePath = DrivePath.new()
		path.append(DrivePath.Piece.BAY_OUT, Vector2i.ZERO, Vector2.ZERO, 1, 1, 0.28, 2.4, 1.6)
		path.append(DrivePath.Piece.STRAIGHT, Vector2i(2, 0), Vector2(4, 0), 1, 1, 0.28, 2.4, 1.6)
		path.append(DrivePath.Piece.BAY_IN, Vector2i(3, 0), Vector2(6, 0), 1, 1, 0.28, 2.4, 1.6)
		path.finish(2.5, true)
		lengths.append(path.length())
		assert_true(path.length() > 5.9, "a whole drive")
		for index: int in range(1, path.points.size()):
			assert_true(path.points[index].x > path.points[index - 1].x, "always drives on eastwards")
	assert_eq(lengths[0], lengths[2])


func test_tiny_town_with_one_dead_end_road() -> void:
	var probe: TrafficProbe = _run_map(TrafficMaps.TINY, 9000, 1, 1)
	assert_true(int(probe.seen.get("parked", 0)) >= 1, "the car comes home")
	assert_true(probe.seen.has("TURN_ROUND"), "turning round at the dead ends")
	probe.finish()


func test_small_grid() -> void:
	var probe: TrafficProbe = _run_map(TrafficMaps.SMALL_GRID, 5000, 5, 3)
	assert_true(int(probe.seen.get("parked", 0)) >= 2, "cars reach their bays")
	assert_true(probe.seen.has("TURN"), "cars take corners")
	assert_false(probe.seen.has("TURN_ROUND"), "no need to turn round in a grid")
	probe.finish()


func test_big_city() -> void:
	var probe: TrafficProbe = _run_map(TrafficMaps.BIG_CITY, 2500, 14, 8, Rect2(-10, -10, 20, 20))
	assert_true(int(probe.seen.get("parked", 0)) >= 1, "cars reach their bays")
	probe.finish()


func test_road_out_of_town() -> void:
	var probe: TrafficProbe = _run_map(TrafficMaps.TO_THE_EDGE, 6000, 4, 2, Rect2(-24, -24, 48, 48))
	assert_true(probe.seen.has("FROM_TUNNEL") and probe.seen.has("TO_TUNNEL"), "through traffic")
	assert_true(int(probe.seen.get("removed", 0)) >= 1, "cars leave town")
	probe.finish()


func test_debug_game_speed_stays_smooth() -> void:
	# x8 at 20 frames a second: big steps, same paths.
	var probe: TrafficProbe = _run_map(TrafficMaps.SMALL_GRID, 600, 5, 3, Rect2(0, 0, 0, 0), 8.0 / 20.0)
	probe.finish()


func test_bulldozing_under_the_traffic() -> void:
	var grid: CityGrid = TrafficMaps.build(TrafficMaps.SMALL_GRID)
	var probe: TrafficProbe = TrafficProbe.new(grid, GameData.get_table("ambient")["cars"], 3)
	probe.run(600, STEP_SECONDS, 5, 3)
	var roads: Array[Vector2i] = grid.get_road_cells()
	for index: int in range(0, roads.size(), 5):
		grid.remove_building(roads[index])
		probe.use_map(grid)
		probe.run(60, STEP_SECONDS, 5, 3)
	for problem: String in probe.problems:
		if not problem.begins_with("off the road") and not problem.begins_with("touched"):
			failures.append(problem)
	probe.finish()


func test_bays_leave_room_and_people_walk_round_them() -> void:
	var grid: CityGrid = TrafficMaps.build(TrafficMaps.TINY)
	var walkways: Walkways = Walkways.new(grid, Walkways.settings_from_data())
	var bays: Array[ParkingBays.Bay] = walkways.get_parking_bays()
	assert_eq(bays.size(), 1, "one house, one bay")
	for bay: ParkingBays.Bay in bays:
		assert_true(grid.is_road(bay.first) and grid.is_road(bay.second), "beside the road")
		assert_false(walkways.has_mid_crossing(bay.first) or walkways.has_mid_crossing(bay.second), "clear of the zebra")
		var middle: Vector2 = (walkways.cell_centre(bay.first) + walkways.cell_centre(bay.second)) / 2.0
		var along: Vector2 = RoadLanes.direction_vector(bay.heading)
		var side: Vector2 = RoadLanes.right_of(bay.heading)
		var from: Vector2 = middle - along * 2.8 + side * PlaceholderArt.SIDEWALK_WALK_LINE
		var to: Vector2 = middle + along * 2.8 + side * PlaceholderArt.SIDEWALK_WALK_LINE
		var walk: WalkRoute = walkways.route_to_point(Vector3(from.x, 0, from.y), Vector3(to.x, 0, to.y), 0.05)
		assert_true(walk.is_valid(), "a way past the bay")
		var passes_behind: bool = false
		for point: Vector3 in walk.points:
			var local: Vector2 = Vector2(point.x, point.z) - middle
			if absf(local.dot(along)) < 1.05:
				passes_behind = true
				assert_true(is_equal_approx(local.dot(side), ParkingBays.WALK_LINE), "walks behind the parked car (%s)" % local.dot(side))
		assert_true(passes_behind, "past it, not round the block")


func test_vehicles_only_park_where_they_can_leave() -> void:
	# A van can't turn round, so in a town of dead ends only cars may park.
	var settings: Dictionary = GameData.get_table("ambient")["cars"]
	for random_seed: int in 12:
		var probe: TrafficProbe = TrafficProbe.new(TrafficMaps.build(TrafficMaps.TINY), settings, random_seed)
		probe.traffic.fill(0, 1)
		for car: TrafficCar in probe.traffic.get_cars():
			assert_true(car.can_turn_round, "%s in a dead-end street" % car.style)
		probe.finish()
