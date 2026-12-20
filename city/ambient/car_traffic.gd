## Cosmetic cars driving around the city's roads (part of [AmbientLife]).
##
## Cars drive cell by cell along precomputed lane polylines from
## [RoadLanes] - keeping to the RIGHT-hand side of the road - choosing a
## random way at every junction (straight on favoured), slowing for
## corners and U-turning at dead ends. A car appears by pulling out of a
## building's entrance or driving in from a road that leaves the district,
## drives a random number of cells, then pulls into a building or drives
## out of town (growing / shrinking as it appears / disappears).
##
## Keeping tidy without physics: a car brakes for the car ahead in its
## lane, for people (townsfolk or the family) in its path, and waits at a
## junction or dead end while another car is in it (one at a time there).
## If it has waited [code]give_up_wait_seconds[/code] it ignores all that
## for a moment, so traffic can never lock up for good.
##
## Performance: one merged mesh per car (one draw call), no physics
## bodies, no per-car scripts: [method step] moves every car in one loop.
## Cars are never pickable (taps only test buildings, badges and family).
class_name CarTraffic
extends Node3D

## A car grows over its first / shrinks over its last this many world
## units when it appears from a building or the edge of town.
const FADE_DISTANCE: float = 0.7

## Seconds a car takes to shrink away when its road is removed under it.
const VANISH_SECONDS: float = 0.3

## Sideways distance (world units) within which something counts as being
## in a car's lane, for other cars and for people.
const LANE_BAND: float = 0.35
const PERSON_BAND: float = 0.45

## How far before a busy junction a waiting car stops.
const JUNCTION_STOP_MARGIN: float = 0.1

## Seconds a car that gave up waiting ignores what is in its way.
const GHOST_SECONDS: float = 2.0

## Below this target speed a car counts as waiting.
const WAITING_SPEED: float = 0.05

## How quickly a car's heading follows the lane (higher = snappier).
const TURN_SMOOTHING: float = 14.0

## No car appears within this distance of another.
const SPAWN_CLEARANCE: float = 1.6

## Building categories cars visit and leave from (not decor or roads).
const VISIT_CATEGORIES: Array[String] = ["home", "shop", "fun"]

## Fallbacks when data/ambient.json "cars" lacks a value.
const DEFAULTS: Dictionary = {
	"lane_offset": 0.42, "cruise_speed": 2.6, "corner_speed": 0.5, "left_turn_speed": 0.6,
	"u_turn_speed": 0.35, "acceleration": 3.0, "braking": 7.0, "gap": 0.45,
	"person_clearance": 1.0, "give_up_wait_seconds": 4.0, "scale": 1.0,
}
const DEFAULT_TRIP_CELLS: Array = [14, 40]

## One car on the road.
class Car:
	extends RefCounted
	## The visible car.
	var node: MeshInstance3D
	## Bumper to bumper (world units).
	var length: float
	## Road cell it is driving through.
	var cell: Vector2i
	## Heading it entered [member cell] with, and will leave it with.
	var entry: int
	var exit: int
	## How it will leave the next cell (-1: [member exit] ends the trip).
	var next_exit: int = -1
	## Lane polyline through [member cell] (cell-local), cumulative
	## lengths along it, and the distance travelled along it.
	var path: PackedVector3Array
	var lengths: PackedFloat32Array
	var distance: float = 0.0
	## Current speed (world units per second).
	var speed: float = 0.0
	## Growing in from a building / the town edge.
	var appearing: bool = false
	## This cell's exit leads into a building or out of town: shrink and go.
	var leaving: bool = false
	## >= 0 while shrinking away in place (its road vanished).
	var vanish_left: float = -1.0
	## Cells to drive before looking for a way to leave.
	var cells_left: int = 0
	## Seconds stuck waiting, and seconds left ignoring obstacles.
	var waited: float = 0.0
	var ghost_left: float = 0.0
	## Smoothed heading (radians about +y; 0 = facing +z).
	var yaw: float = 0.0
	## World position and unit forward vector this frame.
	var position: Vector3
	var forward: Vector3 = Vector3.BACK

	## Total length of [member path].
	func path_length() -> float:
		return lengths[lengths.size() - 1] if not lengths.is_empty() else 0.0

var _city_map: CityMap
var _settings: Dictionary = {}
var _rng: RandomNumberGenerator
var _cast_shadows: bool = false
var _lanes: RoadLanes
var _cars: Array[Car] = []

## Entrance road cell -> Array of {"direction", "building"}: where cars
## can pull into / out of a building from that cell.
var _driveways: Dictionary = {}

## Shared cell (junction / dead end) -> the Car allowed in it.
var _reserved: Dictionary = {}

## Weighted style table and colours from data.
var _styles: Array[Dictionary] = []
var _colours: Array[Color] = []


## Wires the traffic up. [param settings] is data/ambient.json "cars".
func setup(city_map: CityMap, settings: Dictionary, rng: RandomNumberGenerator, cast_shadows: bool) -> void:
	_city_map = city_map
	_settings = settings
	_rng = rng
	_cast_shadows = cast_shadows
	for entry: Variant in settings.get("styles", [{"style": PlaceholderArt.VEHICLE_CAR, "weight": 1}]):
		if entry is Dictionary:
			_styles.append(entry)
	for hex: Variant in settings.get("colours", ["#e9c46a"]):
		_colours.append(Color.from_string(String(hex), Color.WHITE))


## Takes the current road network (after any map change): cars whose road
## or way ahead is gone shrink away, plans through changed roads are redone.
func set_lanes(lanes: RoadLanes) -> void:
	_lanes = lanes
	_rebuild_driveways()
	for car: Car in _cars:
		if car.vanish_left >= 0.0:
			continue
		if not _lanes.is_road(car.cell) or not _is_exit_valid(car.cell, car.exit):
			_start_vanishing(car)
		elif car.next_exit >= 0 and not _is_exit_valid(car.cell + CityGrid.NEIGHBOUR_OFFSETS[car.exit], car.next_exit):
			car.next_exit = _plan_exit(car, car.cell + CityGrid.NEIGHBOUR_OFFSETS[car.exit], car.exit)


## Number of cars (including ones appearing or leaving).
func get_count() -> int:
	return _cars.size()


## Current world positions of every car (tools / tests).
func get_positions() -> Array[Vector3]:
	var positions: Array[Vector3] = []
	for car: Car in _cars:
		positions.append(car.position)
	return positions


## Adds a car. With [param mid_trip] it is placed already driving somewhere
## on the network (used to fill the town when the scene opens); otherwise it
## pulls out of a building or drives in from the edge of town. Returns
## false if there is no road or no free spot right now.
func spawn(mid_trip: bool) -> bool:
	if _lanes == null or _lanes.get_cell_count() == 0:
		return false
	var car: Car = _new_car()
	var placed: bool = _place_mid_trip(car) if mid_trip else _place_at_source(car)
	if not placed:
		return false
	_update_transform(car, 0.0, true)
	car.node = _create_node(car)
	add_child(car.node)
	_update_transform(car, 0.0, true)
	_cars.append(car)
	return true


## Removes every car at once.
func clear() -> void:
	for car: Car in _cars:
		car.node.queue_free()
	_cars.clear()
	_reserved.clear()


## Moves every car by [param delta] seconds. [param people] are the world
## positions of everyone on foot (cars brake for them).
func step(delta: float, people: Array[Vector3]) -> void:
	if _cars.is_empty():
		return
	var cars_by_cell: Dictionary = {}
	for car: Car in _cars:
		if not cars_by_cell.has(car.cell):
			cars_by_cell[car.cell] = []
		(cars_by_cell[car.cell] as Array).append(car)
	var people_by_cell: Dictionary = {}
	for person: Vector3 in people:
		var cell: Vector2i = _city_map.world_to_cell(person)
		if not people_by_cell.has(cell):
			people_by_cell[cell] = []
		(people_by_cell[cell] as Array).append(person)
	for index: int in range(_cars.size() - 1, -1, -1):
		var car: Car = _cars[index]
		if car.vanish_left >= 0.0:
			car.vanish_left -= delta
			if car.vanish_left <= 0.0:
				_remove(index)
			else:
				_update_transform(car, delta, false)
			continue
		_drive(car, delta, cars_by_cell, people_by_cell)
		if car.leaving and car.distance >= car.path_length():
			_remove(index)
		else:
			_update_transform(car, delta, false)


# --- Driving -------------------------------------------------------------------------

func _drive(car: Car, delta: float, cars_by_cell: Dictionary, people_by_cell: Dictionary) -> void:
	var allowed: float = _value("cruise_speed") * _segment_speed_factor(car.entry, car.exit, car.leaving)
	var remaining: float = car.path_length() - car.distance
	var braking: float = _value("braking")
	if not car.leaving and car.next_exit >= 0:
		# Slow down in time for a tighter turn in the next cell.
		var next_speed: float = _value("cruise_speed") * _segment_speed_factor(car.exit, car.next_exit, false)
		allowed = minf(allowed, sqrt(next_speed * next_speed + 2.0 * braking * remaining))
	if car.ghost_left > 0.0:
		car.ghost_left -= delta
	else:
		var blocked: float = _blocked_speed(car, remaining, cars_by_cell, people_by_cell)
		allowed = minf(allowed, blocked)
		if blocked < WAITING_SPEED:
			car.waited += delta
			if car.waited >= _value("give_up_wait_seconds"):
				car.waited = 0.0
				car.ghost_left = GHOST_SECONDS
		else:
			car.waited = 0.0
	var rate: float = _value("acceleration") if allowed > car.speed else braking
	car.speed = move_toward(car.speed, allowed, rate * delta)
	car.distance += car.speed * delta
	while car.distance >= car.path_length() and not car.leaving:
		if not _enter_next_cell(car):
			car.distance = car.path_length()
			car.speed = 0.0
			break


## Highest speed that still stops in time for whatever is ahead: the car in
## front (same lane), a person in the way, or a busy junction/dead end.
func _blocked_speed(car: Car, remaining: float, cars_by_cell: Dictionary, people_by_cell: Dictionary) -> float:
	var braking: float = _value("braking")
	var limit: float = INF
	var ahead_cell: Vector2i = car.cell + CityGrid.NEIGHBOUR_OFFSETS[car.exit]
	for cell: Vector2i in [car.cell, ahead_cell]:
		for other: Variant in cars_by_cell.get(cell, []):
			if other == car:
				continue
			var gap: float = _gap_ahead(car, (other as Car).position, LANE_BAND) - ((other as Car).length + car.length) / 2.0
			limit = minf(limit, sqrt(2.0 * braking * maxf(gap - _value("gap"), 0.0)))
		for person: Variant in people_by_cell.get(cell, []):
			var gap: float = _gap_ahead(car, person, PERSON_BAND) - car.length / 2.0
			if gap < _value("person_clearance"):
				limit = minf(limit, sqrt(2.0 * braking * maxf(gap - _value("person_clearance") * 0.4, 0.0)))
	if not car.leaving and _is_taken_by_other(ahead_cell, car):
		limit = minf(limit, sqrt(2.0 * braking * maxf(remaining - JUNCTION_STOP_MARGIN, 0.0)))
	return limit


## Distance ahead of [param car] along its heading to [param point] if
## the point is within [param band] of its lane, else INF.
func _gap_ahead(car: Car, point: Vector3, band: float) -> float:
	var offset: Vector3 = point - car.position
	offset.y = 0.0
	var along: float = offset.dot(car.forward)
	if along <= 0.0:
		return INF
	if (offset - car.forward * along).length() > band:
		return INF
	return along


## Moves the car into the next cell along its exit. Returns false (the
## car waits at the edge) if that cell is a junction another car is in.
func _enter_next_cell(car: Car) -> bool:
	var next_cell: Vector2i = car.cell + CityGrid.NEIGHBOUR_OFFSETS[car.exit]
	if car.ghost_left <= 0.0 and _is_taken_by_other(next_cell, car):
		return false
	var overshoot: float = car.distance - car.path_length()
	_release(car)
	car.cell = next_cell
	car.entry = car.exit
	car.exit = car.next_exit if car.next_exit >= 0 and _is_exit_valid(next_cell, car.next_exit) else _plan_exit(car, next_cell, car.entry)
	car.cells_left -= 1
	car.appearing = false
	_begin_segment(car)
	car.distance = overshoot
	return true


## Sets the lane path for the car's current cell/entry/exit, reserves a
## shared cell and plans the next cell's exit.
func _begin_segment(car: Car) -> void:
	car.path = RoadLanes.lane_path(car.entry, car.exit, _value("lane_offset"))
	car.lengths = _cumulative_lengths(car.path)
	car.distance = 0.0
	car.leaving = not _lanes.has_road_towards(car.cell, car.exit)
	if _lanes.is_shared_cell(car.cell):
		_reserved[car.cell] = car
	car.next_exit = -1 if car.leaving else _plan_exit(car, car.cell + CityGrid.NEIGHBOUR_OFFSETS[car.exit], car.exit)


## How to leave [param cell] (entered heading [param entry]): once the
## trip is over, into a building or out of town if possible; before that,
## a random road (never leaving town early when there is another way).
func _plan_exit(car: Car, cell: Vector2i, entry: int) -> int:
	var leave_ways: Array[int] = _border_exits(cell)
	if car.cells_left <= 0:
		for driveway: Dictionary in _driveways.get(cell, []):
			if int(driveway["direction"]) != RoadLanes.reverse(entry):
				return int(driveway["direction"])
		return _lanes.choose_exit(cell, entry, _rng.randf(), leave_ways)
	return _lanes.choose_exit(cell, entry, _rng.randf(), [], leave_ways)


func _border_exits(cell: Vector2i) -> Array[int]:
	var exits: Array[int] = []
	for direction: int in RoadLanes.DIRECTION_COUNT:
		if _lanes.is_border_exit(cell, direction):
			exits.append(direction)
	return exits


## True if a car in [param cell] may leave heading [param direction]:
## onto a road, out of town, or into a building's driveway.
func _is_exit_valid(cell: Vector2i, direction: int) -> bool:
	if _lanes.has_road_towards(cell, direction) or _lanes.is_border_exit(cell, direction):
		return true
	for driveway: Dictionary in _driveways.get(cell, []):
		if int(driveway["direction"]) == direction:
			return true
	return false


func _segment_speed_factor(entry: int, exit: int, leaving: bool) -> float:
	if leaving:
		return _value("corner_speed")
	match RoadLanes.turn_kind(entry, exit):
		RoadLanes.Turn.RIGHT:
			return _value("corner_speed")
		RoadLanes.Turn.LEFT:
			return _value("left_turn_speed")
		RoadLanes.Turn.U_TURN:
			return _value("u_turn_speed")
	return 1.0


func _is_taken_by_other(cell: Vector2i, car: Car) -> bool:
	var holder: Variant = _reserved.get(cell)
	return holder != null and holder != car


func _release(car: Car) -> void:
	if _reserved.get(car.cell) == car:
		_reserved.erase(car.cell)


# --- Appearing and leaving -----------------------------------------------------------

func _new_car() -> Car:
	var car: Car = Car.new()
	var trip: Array = _settings.get("trip_cells", DEFAULT_TRIP_CELLS)
	car.cells_left = _rng.randi_range(int(trip[0]), int(trip[1]))
	return car


## Pulls out of a random building or drives in from the edge of town; with
## neither available, fades in on a random road.
func _place_at_source(car: Car) -> bool:
	var sources: Array[Dictionary] = []
	for cell: Vector2i in _driveways:
		for driveway: Dictionary in _driveways[cell]:
			sources.append({"cell": cell, "direction": RoadLanes.reverse(int(driveway["direction"]))})
	sources.append_array(_lanes.get_border_entries())
	if sources.is_empty():
		return _place_mid_trip(car, true)
	var source: Dictionary = sources[_rng.randi_range(0, sources.size() - 1)]
	return _try_place(car, source["cell"], int(source["direction"]), 0.0, true)


## Somewhere random on the network, already driving.
func _place_mid_trip(car: Car, fade_in: bool = false) -> bool:
	var cells: Array[Vector2i] = _lanes.get_cells()
	var cell: Vector2i = cells[_rng.randi_range(0, cells.size() - 1)]
	var entries: Array[int] = []
	for direction: int in RoadLanes.DIRECTION_COUNT:
		if _lanes.has_road_towards(cell, RoadLanes.reverse(direction)):
			entries.append(direction)
	if entries.is_empty():
		entries.append(_rng.randi_range(0, RoadLanes.DIRECTION_COUNT - 1))
	var entry: int = entries[_rng.randi_range(0, entries.size() - 1)]
	# Fading in starts at the cell edge, so it grows over its first stretch.
	return _try_place(car, cell, entry, 0.0 if fade_in else _rng.randf_range(0.0, 0.8), fade_in)


## Places [param car] entering [param cell] heading [param entry],
## [param progress] (share) along its lane, unless another car is too
## close or the cell is a busy junction.
func _try_place(car: Car, cell: Vector2i, entry: int, progress: float, fade_in: bool) -> bool:
	if _reserved.has(cell):
		return false
	car.cell = cell
	car.entry = entry
	car.exit = _plan_exit(car, cell, entry)
	car.path = RoadLanes.lane_path(car.entry, car.exit, _value("lane_offset"))
	car.lengths = _cumulative_lengths(car.path)
	var start: Vector3 = _city_map.cell_to_world(cell) + _point_along(car.path, car.lengths, car.path_length() * progress)
	for other: Car in _cars:
		if other.position.distance_to(start) < SPAWN_CLEARANCE:
			return false
	_begin_segment(car)
	car.distance = car.path_length() * progress
	car.appearing = fade_in
	car.speed = 0.0 if fade_in else _value("cruise_speed") * 0.5
	return true


func _start_vanishing(car: Car) -> void:
	car.vanish_left = VANISH_SECONDS
	_release(car)


func _remove(index: int) -> void:
	var car: Car = _cars[index]
	_release(car)
	car.node.queue_free()
	_cars.remove_at(index)


## Every building cars can visit, by the road cell in front of it.
func _rebuild_driveways() -> void:
	_driveways.clear()
	for building: Dictionary in _city_map.get_buildings():
		var definition: Dictionary = _city_map.get_definition(building)
		if not VISIT_CATEGORIES.has(String(definition.get("category", ""))):
			continue
		var entrance: Vector2i = _city_map.get_building_entrance_cell(building)
		if entrance == CityGrid.NO_CELL or not _lanes.is_road(entrance):
			continue
		for direction: int in RoadLanes.DIRECTION_COUNT:
			if _city_map.get_building_at(entrance + CityGrid.NEIGHBOUR_OFFSETS[direction]) == building:
				if not _driveways.has(entrance):
					_driveways[entrance] = []
				(_driveways[entrance] as Array).append({"direction": direction, "building": building})
				break


# --- Drawing -----------------------------------------------------------------------

func _create_node(car: Car) -> MeshInstance3D:
	var style: String = _pick_style()
	car.length = PlaceholderArt.get_vehicle_length(style) * _value("scale")
	var node: MeshInstance3D = MeshInstance3D.new()
	node.name = "Car"
	node.mesh = PlaceholderArt.create_vehicle_mesh(style, _colours[_rng.randi_range(0, _colours.size() - 1)])
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if _cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


func _pick_style() -> String:
	var total: float = 0.0
	for entry: Dictionary in _styles:
		total += float(entry.get("weight", 1.0))
	var pick: float = _rng.randf() * total
	for entry: Dictionary in _styles:
		pick -= float(entry.get("weight", 1.0))
		if pick < 0.0:
			return String(entry.get("style", PlaceholderArt.VEHICLE_CAR))
	return PlaceholderArt.VEHICLE_CAR


## Puts the car where its distance along the lane says, turned along the
## lane (smoothly unless [param snap]) and scaled while appearing/leaving.
func _update_transform(car: Car, delta: float, snap: bool) -> void:
	var local: Vector3 = _point_along(car.path, car.lengths, car.distance)
	car.position = _city_map.cell_to_world(car.cell) + local
	var tangent: Vector3 = _tangent_along(car.path, car.lengths, car.distance)
	if tangent != Vector3.ZERO:
		car.forward = tangent
	var wanted_yaw: float = atan2(car.forward.x, car.forward.z)
	car.yaw = wanted_yaw if snap else lerp_angle(car.yaw, wanted_yaw, 1.0 - exp(-TURN_SMOOTHING * delta))
	if car.node == null:
		return
	var grow: float = 1.0
	if car.vanish_left >= 0.0:
		grow = car.vanish_left / VANISH_SECONDS
	elif car.appearing:
		grow = car.distance / FADE_DISTANCE
	elif car.leaving:
		grow = (car.path_length() - car.distance) / FADE_DISTANCE
	grow = clampf(grow, 0.01, 1.0) * _value("scale")
	car.node.transform = Transform3D(Basis(Vector3.UP, car.yaw).scaled(Vector3.ONE * grow), car.position)


static func _cumulative_lengths(points: PackedVector3Array) -> PackedFloat32Array:
	var lengths: PackedFloat32Array = [0.0]
	for index: int in range(1, points.size()):
		lengths.append(lengths[index - 1] + points[index - 1].distance_to(points[index]))
	return lengths


## Point [param distance] along a polyline with cumulative [param lengths].
static func _point_along(points: PackedVector3Array, lengths: PackedFloat32Array, distance: float) -> Vector3:
	var index: int = _segment_index(lengths, distance)
	var span: float = lengths[index + 1] - lengths[index]
	var t: float = clampf((distance - lengths[index]) / span, 0.0, 1.0) if span > 0.0 else 0.0
	return points[index].lerp(points[index + 1], t)


static func _tangent_along(points: PackedVector3Array, lengths: PackedFloat32Array, distance: float) -> Vector3:
	var index: int = _segment_index(lengths, distance)
	return (points[index + 1] - points[index]).normalized()


static func _segment_index(lengths: PackedFloat32Array, distance: float) -> int:
	var index: int = 0
	while index < lengths.size() - 2 and lengths[index + 1] < distance:
		index += 1
	return index


func _value(key: String) -> float:
	return float(_settings.get(key, DEFAULTS[key]))
