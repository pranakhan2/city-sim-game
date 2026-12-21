## Cosmetic cars driving around the city's roads (part of [AmbientLife]).
##
## Cars drive cell by cell along precomputed lane polylines from
## [RoadLanes] - keeping to the RIGHT-hand side of the road - choosing a
## random way at every junction (straight on favoured), slowing for
## corners. A car appears by pulling out of a building's entrance, out of
## the end of a dead-end road or driving in from a road that leaves the
## district, drives a random number of cells (avoiding dead ends while it
## can), then pulls into a building, the end of a dead end or drives out of
## town (growing / shrinking as it appears / disappears - at the kerb, so
## it never drives over the pavement).
##
## Keeping tidy without physics:
## - a car keeps [code]gap[/code] behind the car ahead in its lane (never
##   mistaking oncoming traffic seen across a turn for it) and, when that
##   one is queuing, stops short of a zebra rather than on it;
## - junctions and dead ends take one car at a time; a bend takes cars
##   one way at a time (car bodies swing across the other lane on the
##   tight turn). A car books the next such cell - and the one after, if it
##   drives straight on into another - as it gets close, stops with its
##   bumper well back while it may not have it, goes in the order the
##   waiting cars arrived, and frees it once its tail is out;
## - it pulls into a driveway only by turning right (into its own side),
##   except in a junction or dead end it has to itself, and pulls out of
##   one into the near lane;
## - the body turns along the line between its wheels, so a long one
##   follows a curve instead of swinging out across the next lane;
## - **zebra crossings** ([Walkways]): a car stops before the line (any
##   part of its body, not just its middle) for anyone on or walking up to
##   a crossing, marks crossings it is on or can no longer stop for (people
##   wait at the kerb for it), and after [code]crossing_patience_seconds[/code]
##   of waiting takes its turn (people not yet on the crossing let it go).
##   People are never in the carriageway anywhere else, so cars never slow
##   for them elsewhere.
## If a car has waited [code]give_up_wait_seconds[/code] in all it ignores
## the other cars for a moment, so traffic can never lock up for good
## (counted in [member stats]; it should almost never happen). Even then it
## stops for anyone on a zebra and keeps the kerb waiting.
##
## Performance: one merged mesh per car (one draw call), no physics
## bodies, no per-car scripts: [method step] moves every car in one loop.
## Cars are never pickable (taps only test buildings, badges and family).
class_name CarTraffic
extends Node3D

## A car grows over its first / shrinks over its last this many world
## units when it appears / disappears. At least half the longest car, so a
## shrinking car's bumper never passes the end of its path (the kerb).
const FADE_DISTANCE: float = 0.9

## Seconds a car takes to shrink away when its road is removed under it.
const VANISH_SECONDS: float = 0.3

## Sideways distance (world units) within which another car counts as
## being in this car's lane.
const LANE_BAND: float = 0.35

## How far before a busy junction / bend a waiting car's bumper stops:
## clear of the zebra at the junction's mouth (and the people on it) and
## of the front corner of a long vehicle swinging out of the turn.
const JUNCTION_STOP_MARGIN: float = 0.65

## A car books the junction ahead once its bumper is within its stopping
## distance plus this much of it.
const RESERVE_LOOKAHEAD: float = 0.35

## A car frees the junction behind it once its tail is this far out.
const TAIL_CLEARANCE: float = 0.05

## Seconds a car that gave up waiting ignores what is in its way.
const GHOST_SECONDS: float = 2.0

## Below this target speed a car counts as waiting.
const WAITING_SPEED: float = 0.05

## The car ahead counts as queuing (keep zebras clear) below this speed.
const QUEUE_SPEED: float = 0.5

## A car counts as committed to a crossing (people wait) when its bumper
## is closer to the stop line than its stopping distance plus this many
## seconds of driving plus this margin.
const COMMIT_SECONDS: float = 0.12
const COMMIT_MARGIN: float = 0.06
## A car stopping for people may brake this many times harder than
## usual; one that can't stop even so drives on (it was committed, so
## nobody should have stepped out). Its bumper counts as on the zebra
## within this distance of it.
const EMERGENCY_BRAKING: float = 2.0
const CAN_STOP_TOLERANCE: float = 0.04

## People on a zebra overhang it a little (their body, and walking a
## touch to one side of its middle line): a car treats this much either
## side of the stripes as part of the crossing.
const PERSON_CLEARANCE: float = 0.22
## Half the widest vehicle body as drawn (a bus at the data scale, with a
## little to spare): how far either side of its lane line a car reaches.
const BODY_HALF_WIDTH: float = 0.28
## A car whose heading is this far from ours (dot product of the two
## forward vectors) is oncoming traffic, never the car ahead: mid-turn,
## the line ahead sweeps across the other lane.
const ONCOMING_DOT: float = -0.5

## Where a car's wheels are, as a share of its length either side of the
## middle: the body turns along the line between them.
const AXLE_SHARE: float = 0.32
## Shortest wheel-to-wheel line worth turning along (a car shrunk to
## nothing while appearing).
const MIN_CHORD: float = 0.001
## How quickly a car's heading follows the lane (higher = snappier).
const TURN_SMOOTHING: float = 14.0

## No car appears within this distance of another.
const SPAWN_CLEARANCE: float = 1.6

## Building categories cars visit and leave from (not decor or roads).
const VISIT_CATEGORIES: Array[String] = ["home", "shop", "fun"]

## Fallbacks when data/ambient.json "cars" lacks a value.
const DEFAULTS: Dictionary = {
	"lane_offset": 0.3, "cruise_speed": 2.6, "corner_speed": 0.5, "left_turn_speed": 0.6,
	"u_turn_speed": 0.35, "acceleration": 3.0, "braking": 7.0, "gap": 0.45,
	"crossing_stop_margin": 0.05, "crossing_patience_seconds": 2.0,
	"give_up_wait_seconds": 6.0, "scale": 1.05,
}
const DEFAULT_TRIP_CELLS: Array = [14, 40]

## Counters for tools and benchmarks (since the game started):
## "ghost_through" - a car gave up waiting and drove through;
## "crossing_stops" - a car came to a stop for people at a crossing;
## "priority_turns" - a car waited long enough to take its turn.
static var stats: Dictionary = {"ghost_through": 0, "crossing_stops": 0, "priority_turns": 0}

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
	## The cell it came from and the lane it took there (its tail may still
	## be over a crossing there).
	var previous_cell: Vector2i = CityGrid.NO_CELL
	var previous_path: PackedVector3Array
	var previous_length: float = 0.0
	var previous_lengths: PackedFloat32Array
	## Crossing-zone kinds keyed for the interval cache of each segment.
	var path_key: String = ""
	var previous_key: String = ""
	## Current speed (world units per second).
	var speed: float = 0.0
	## Growing in from a building / the town edge.
	var appearing: bool = false
	## This cell's exit leads into a building, a dead end or out of town: shrink and go.
	var leaving: bool = false
	## >= 0 while shrinking away in place (its road vanished).
	var vanish_left: float = -1.0
	## Cells to drive before looking for a way to leave.
	var cells_left: int = 0
	## Seconds stuck waiting, and seconds left ignoring obstacles.
	var waited: float = 0.0
	var ghost_left: float = 0.0
	## Seconds stopped for the crossing it is waiting at, and the crossing
	## it has taken its turn at (-1 none).
	var crossing_wait: float = 0.0
	var waiting_crossing: int = -1
	var priority_crossing: int = -1
	## Junction / dead-end / bend cells this car has booked.
	var held: Array[Vector2i] = []
	## The junction / bend it is queuing for (NO_CELL: none).
	var queued_cell: Vector2i = CityGrid.NO_CELL
	## Braking hard for people who stepped out late (this frame).
	var emergency: bool = false
	## Smoothed heading (radians about +y; 0 = facing +z).
	var yaw: float = 0.0
	## World position (on the lane line) and unit forward vector this frame.
	var position: Vector3
	## Where the body is drawn: between its wheels, so a touch inside the
	## lane line on a curve.
	var body_position: Vector3
	var forward: Vector3 = Vector3.BACK

	## Total length of [member path].
	func path_length() -> float:
		return lengths[lengths.size() - 1] if not lengths.is_empty() else 0.0

var _city_map: CityMap
var _settings: Dictionary = {}
var _rng: RandomNumberGenerator
var _cast_shadows: bool = false
var _lanes: RoadLanes
var _walkways: Walkways
var _cars: Array[Car] = []

## Entrance road cell -> Array of {"direction", "building"}: where cars
## can pull into / out of a building from that cell.
var _driveways: Dictionary = {}

## Shared cell (junction / dead end) -> the Car allowed in it.
var _reserved: Dictionary = {}

## Bend cell -> {Car: heading it entered with}: the cars in or booked
## into that bend. Cars may follow each other round a bend, but never
## meet one coming the other way there (bodies swing across on the turn).
var _bend_users: Dictionary = {}

## Controlled cell -> {Car: frame it started waiting}: cars stopped
## before it. The longest-waiting car goes next, so no car waits forever
## at a busy junction.
var _queues: Dictionary = {}

## Weighted style table and colours from data.
var _styles: Array[Dictionary] = []
var _colours: Array[Color] = []

## "segment key|crossing kind" -> Vector2(start, end) distances along that
## lane path where it runs over the zebra (Vector2(-1, -1): it doesn't).
static var _interval_cache: Dictionary = {}

## hash(lane path) -> its cumulative lengths (see [method _lengths_of]).
static var _lengths_cache: Dictionary = {}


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


## Takes the current road network and its crossings (after any map
## change): cars whose road or way ahead is gone shrink away, plans
## through changed roads are redone.
func set_lanes(lanes: RoadLanes, walkways: Walkways) -> void:
	_lanes = lanes
	_walkways = walkways
	_rebuild_driveways()
	for car: Car in _cars:
		car.waiting_crossing = -1
		car.priority_crossing = -1
		if car.vanish_left >= 0.0:
			continue
		if not _lanes.is_road(car.cell) or not _is_exit_valid(car.cell, car.exit):
			_start_vanishing(car)
		elif car.next_exit >= 0 and not _is_exit_valid(car.cell + CityGrid.NEIGHBOUR_OFFSETS[car.exit], car.next_exit):
			car.next_exit = _plan_exit(car, car.cell + CityGrid.NEIGHBOUR_OFFSETS[car.exit], car.exit)
		if not _lanes.is_road(car.previous_cell):
			car.previous_cell = CityGrid.NO_CELL
	_rebook_all()


## After a map change cells may have become (or stopped being) junctions
## and bends: drop every booking and queue, and book again each car's
## own cell. Cars book ahead again as they drive.
func _rebook_all() -> void:
	_reserved.clear()
	_bend_users.clear()
	_queues.clear()
	for car: Car in _cars:
		car.held.clear()
		car.queued_cell = CityGrid.NO_CELL
		if car.vanish_left < 0.0 and _is_controlled(car.cell):
			_book(car, car.cell, car.entry)


## Number of cars (including ones appearing or leaving).
func get_count() -> int:
	return _cars.size()


## Current world positions of every car (tools / tests).
func get_positions() -> Array[Vector3]:
	var positions: Array[Vector3] = []
	for car: Car in _cars:
		positions.append(car.position)
	return positions


## Every car's footprint right now, for tools that check overlaps:
## {"position": Vector3, "forward": Vector3, "length": float, "width":
## float} (world units, scaled as drawn).
func get_footprints() -> Array[Dictionary]:
	var footprints: Array[Dictionary] = []
	for car: Car in _cars:
		var grow: float = car.node.scale.x if car.node != null else 1.0
		footprints.append({"position": car.body_position, "forward": car.forward,
			"length": car.length / _value("scale") * grow, "width": PlaceholderArt.get_vehicle_width(_style_of(car)) * grow,
			"speed": car.speed})
	return footprints


## Adds a car. With [param mid_trip] it is placed already driving somewhere
## on the network (used to fill the town when the scene opens); otherwise it
## pulls out of a building or a dead end, or drives in from the edge of
## town. Returns false if there is no road or no free spot right now.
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
	_bend_users.clear()
	_queues.clear()


## Moves every car by [param delta] seconds.
func step(delta: float) -> void:
	if _cars.is_empty():
		return
	var cars_by_cell: Dictionary = {}
	for car: Car in _cars:
		if not cars_by_cell.has(car.cell):
			cars_by_cell[car.cell] = []
		(cars_by_cell[car.cell] as Array).append(car)
	var frame: int = Engine.get_process_frames()
	for index: int in range(_cars.size() - 1, -1, -1):
		var car: Car = _cars[index]
		if car.vanish_left >= 0.0:
			car.vanish_left -= delta
			if car.vanish_left <= 0.0:
				_remove(index)
			else:
				_update_transform(car, delta, false)
			continue
		_drive(car, delta, cars_by_cell, frame)
		if car.leaving and car.distance >= car.path_length():
			_remove(index)
		else:
			_update_transform(car, delta, false)


# --- Driving -------------------------------------------------------------------------

func _drive(car: Car, delta: float, cars_by_cell: Dictionary, frame: int) -> void:
	var allowed: float = _value("cruise_speed") * _segment_speed_factor(car.entry, car.exit, car.leaving)
	var remaining: float = car.path_length() - car.distance
	var braking: float = _value("braking")
	if not car.leaving and car.next_exit >= 0:
		# Slow down in time for a tighter turn in the next cell.
		var next_speed: float = _value("cruise_speed") * _segment_speed_factor(car.exit, car.next_exit, false)
		allowed = minf(allowed, sqrt(next_speed * next_speed + 2.0 * braking * remaining))
	if car.ghost_left > 0.0:
		# Even a car that gave up waiting never drives into someone on a zebra.
		car.ghost_left -= delta
		var occupied: float = _occupied_crossing_speed(car, _crossings_near(car), frame)
		car.emergency = occupied < car.speed
		allowed = minf(allowed, occupied)
	else:
		var crossings: Array = _crossings_near(car)
		var blocked: float = minf(_blocked_speed(car, remaining, cars_by_cell, crossings, frame),
			_crossing_speed(car, delta, crossings, frame))
		allowed = minf(allowed, blocked)
		if blocked < WAITING_SPEED:
			car.waited += delta
			if car.waited >= _value("give_up_wait_seconds"):
				car.waited = 0.0
				car.ghost_left = GHOST_SECONDS
				stats["ghost_through"] = int(stats["ghost_through"]) + 1
		else:
			car.waited = 0.0
	var rate: float = _value("acceleration") if allowed > car.speed else braking
	if car.emergency and allowed < car.speed:
		rate = braking * EMERGENCY_BRAKING
	car.speed = move_toward(car.speed, allowed, rate * delta)
	car.distance += car.speed * delta
	while car.distance >= car.path_length() and not car.leaving:
		if not _enter_next_cell(car):
			car.distance = car.path_length()
			car.speed = 0.0
			break
	if car.previous_cell != CityGrid.NO_CELL and car.distance >= car.length / 2.0 + TAIL_CLEARANCE:
		_release_cell(car, car.previous_cell)


## Highest speed that still stops in time for the car ahead (same lane)
## or a junction / dead end / bend it may not enter yet; books the next
## one when it is free, it is this car's turn and the car gets close.
func _blocked_speed(car: Car, remaining: float, cars_by_cell: Dictionary, crossings: Array, frame: int) -> float:
	var braking: float = _value("braking")
	var limit: float = INF
	var front: float = car.distance + car.length / 2.0
	var ahead_cell: Vector2i = car.cell + CityGrid.NEIGHBOUR_OFFSETS[car.exit]
	for cell: Vector2i in [car.cell, ahead_cell]:
		for other: Variant in cars_by_cell.get(cell, []):
			if other == car:
				continue
			var other_car: Car = other
			if other_car.forward.dot(car.forward) < ONCOMING_DOT:
				continue  # Coming the other way in its own lane (seen across a turn).
			var gap: float = _gap_ahead(car, other_car.position, LANE_BAND) - (other_car.length + car.length) / 2.0
			if gap == INF:
				continue
			limit = minf(limit, sqrt(2.0 * braking * maxf(gap - _value("gap"), 0.0)))
			if other_car.speed < QUEUE_SPEED:
				limit = minf(limit, _keep_crossings_clear(car, front, front + maxf(gap - _value("gap"), 0.0), crossings))
	if not car.leaving and _is_controlled(ahead_cell):
		# Book the next junction / bend - and the one after it, if the car
		# drives straight on into another - or stop short of it. Booking
		# both at once keeps two cars from each holding what the other needs.
		var to_cell: float = remaining - car.length / 2.0
		var after_cell: Vector2i = ahead_cell + CityGrid.NEIGHBOUR_OFFSETS[car.next_exit] if car.next_exit >= 0 else CityGrid.NO_CELL
		var book_after: bool = after_cell != CityGrid.NO_CELL and _is_controlled(after_cell)
		var free: bool = _can_enter(car, ahead_cell, car.exit) and (not book_after or _can_enter(car, after_cell, car.next_exit))
		if not free or (not car.held.has(ahead_cell) and _waited_longer_than(ahead_cell, car)):
			_join_queue(ahead_cell, car, frame)
			limit = minf(limit, sqrt(2.0 * braking * maxf(to_cell - JUNCTION_STOP_MARGIN, 0.0)))
		elif to_cell <= car.speed * car.speed / (2.0 * braking) + RESERVE_LOOKAHEAD:
			_leave_queue(ahead_cell, car)
			_book(car, ahead_cell, car.exit)
			if book_after:
				_book(car, after_cell, car.next_exit)
	return limit


## When the car would come to rest (bumper at [param stop_front]) with its
## body on a zebra, it stops short of the zebra instead.
func _keep_crossings_clear(car: Car, front: float, stop_front: float, crossings: Array) -> float:
	var limit: float = INF
	var margin: float = _value("crossing_stop_margin")
	for crossing: Array in crossings:
		var start: float = crossing[1]
		var end: float = crossing[2]
		if front > start - margin:
			continue
		if stop_front > start - margin and stop_front - car.length < end:
			limit = minf(limit, sqrt(2.0 * _value("braking") * maxf(start - margin - front, 0.0)))
	return limit


## Highest speed that still stops before a zebra someone is on or walking
## up to; marks crossings this car is on / can't stop for, and takes its
## turn after waiting long enough.
func _crossing_speed(car: Car, delta: float, crossings: Array, frame: int) -> float:
	if _walkways == null:
		return INF
	var braking: float = _value("braking")
	var half: float = car.length / 2.0
	var front: float = car.distance + half
	var rear: float = car.distance - half
	var stopping: float = car.speed * car.speed / (2.0 * braking)
	var hard_stopping: float = stopping / EMERGENCY_BRAKING
	var limit: float = INF
	var waiting_for: int = -1
	car.emergency = false
	for crossing: Array in crossings:
		var id: int = crossing[0]
		var start: float = crossing[1]
		var end: float = crossing[2]
		if rear > end:
			if car.priority_crossing == id:
				car.priority_crossing = -1
			continue
		if front > start - CAN_STOP_TOLERANCE:
			_walkways.mark_car_committed(id, frame)
			continue
		var gap: float = start - _value("crossing_stop_margin") - front
		var claimed: bool = _walkways.is_occupied(id, frame) \
			or (_walkways.is_approached(id, frame) and car.priority_crossing != id)
		if claimed and gap >= hard_stopping - CAN_STOP_TOLERANCE:
			var crossing_limit: float = sqrt(2.0 * braking * maxf(gap, 0.0))
			if crossing_limit < limit:
				limit = crossing_limit
				waiting_for = id
			car.emergency = car.emergency or gap < stopping
			continue
		if gap < stopping + car.speed * COMMIT_SECONDS + COMMIT_MARGIN:
			_walkways.mark_car_committed(id, frame)
		if car.priority_crossing == id:
			_walkways.assert_car_priority(id, frame)
	_update_crossing_wait(car, delta, limit, waiting_for, frame)
	return limit


## Highest speed that stops before a zebra someone is on right now (the
## only rule a ghosting car still keeps; people always walk off a zebra,
## so this cannot deadlock).
func _occupied_crossing_speed(car: Car, crossings: Array, frame: int) -> float:
	if _walkways == null:
		return INF
	var front: float = car.distance + car.length / 2.0
	var limit: float = INF
	var rear: float = car.distance - car.length / 2.0
	var stopping: float = car.speed * car.speed / (2.0 * _value("braking"))
	for crossing: Array in crossings:
		var id: int = crossing[0]
		var start: float = crossing[1]
		if rear > float(crossing[2]):
			continue
		var gap: float = start - _value("crossing_stop_margin") - front
		if front > start - CAN_STOP_TOLERANCE or not _walkways.is_occupied(id, frame):
			# On it or nearly there: people at the kerb must still wait.
			if gap < stopping + car.speed * COMMIT_SECONDS + COMMIT_MARGIN:
				_walkways.mark_car_committed(id, frame)
			continue
		limit = minf(limit, sqrt(2.0 * _value("braking") * EMERGENCY_BRAKING * maxf(gap, 0.0)))
	return limit


## Counts how long the car has been stopped for one crossing; past the
## patience it takes its turn (people still on the zebra finish first).
func _update_crossing_wait(car: Car, delta: float, limit: float, waiting_for: int, frame: int) -> void:
	if waiting_for != car.waiting_crossing:
		car.waiting_crossing = waiting_for
		car.crossing_wait = 0.0
	if waiting_for < 0 or limit >= WAITING_SPEED or car.speed > WAITING_SPEED:
		return
	if car.crossing_wait == 0.0:
		stats["crossing_stops"] = int(stats["crossing_stops"]) + 1
	car.crossing_wait += delta
	if car.crossing_wait >= _value("crossing_patience_seconds"):
		if car.priority_crossing != waiting_for:
			stats["priority_turns"] = int(stats["priority_turns"]) + 1
		car.priority_crossing = waiting_for
		_walkways.assert_car_priority(waiting_for, frame)


## Crossings the car's body or path runs over, in the previous, current
## and next cell: [id, start, end] as distances along the current lane
## path (negative: behind, beyond its length: in the next cell).
func _crossings_near(car: Car) -> Array:
	var near: Array = []
	if _walkways == null:
		return near
	if car.previous_cell != CityGrid.NO_CELL:
		_append_crossings(near, car.previous_cell, car.previous_path, car.previous_key, -car.previous_length)
	_append_crossings(near, car.cell, car.path, car.path_key, 0.0)
	if not car.leaving and car.next_exit >= 0:
		var next_cell: Vector2i = car.cell + CityGrid.NEIGHBOUR_OFFSETS[car.exit]
		var next_key: String = "%d_%d_n" % [car.exit, car.next_exit]
		var next_path: PackedVector3Array = RoadLanes.lane_path(car.exit, car.next_exit, _value("lane_offset"))
		_append_crossings(near, next_cell, next_path, next_key, car.path_length())
	return near


func _append_crossings(near: Array, cell: Vector2i, path: PackedVector3Array, key: String, offset: float) -> void:
	for id: Variant in _walkways.get_cell_crossings(cell):
		var kind: int = int(_walkways.get_crossing(int(id))["kind"])
		var interval: Vector2 = _path_interval(path, key, kind)
		if interval.x >= 0.0:
			near.append([int(id), interval.x + offset - PERSON_CLEARANCE, interval.y + offset + PERSON_CLEARANCE])


## Where along [param path] any part of a car body (centre line and both
## sides, [constant BODY_HALF_WIDTH] out) runs over the zebra of
## [param kind] (cached per lane path and kind): exact segment clipping.
## The sides matter on a turn, where a front corner reaches the zebra
## well before the centre line does.
static func _path_interval(path: PackedVector3Array, key: String, kind: int) -> Vector2:
	var cache_key: String = "%s|%d" % [key, kind]
	if _interval_cache.has(cache_key):
		return _interval_cache[cache_key]
	var zone: Rect2 = Walkways.crossing_zone(kind)
	var interval: Vector2 = Vector2(-1.0, -1.0)
	var travelled: float = 0.0
	for index: int in range(1, path.size()):
		var a: Vector2 = Vector2(path[index - 1].x, path[index - 1].z)
		var b: Vector2 = Vector2(path[index].x, path[index].z)
		var length: float = a.distance_to(b)
		var side_a: Vector2 = _path_normal(path, index - 1) * BODY_HALF_WIDTH
		var side_b: Vector2 = _path_normal(path, index) * BODY_HALF_WIDTH
		for side: float in [-1.0, 0.0, 1.0]:
			var clip: Vector2 = _clip_segment(a + side_a * side, b + side_b * side, zone)
			if clip.x < 0.0:
				continue
			var enter: float = travelled + length * clip.x
			var leave: float = travelled + length * clip.y
			interval.x = enter if interval.x < 0.0 else minf(interval.x, enter)
			interval.y = maxf(interval.y, leave)
		travelled += length
	_interval_cache[cache_key] = interval
	return interval


## Unit left-hand normal of [param path] at point [param index] (averaged
## over the segments either side), in the ground plane.
static func _path_normal(path: PackedVector3Array, index: int) -> Vector2:
	var from: Vector3 = path[maxi(index - 1, 0)]
	var to: Vector3 = path[mini(index + 1, path.size() - 1)]
	var along: Vector2 = Vector2(to.x - from.x, to.z - from.z).normalized()
	return Vector2(-along.y, along.x)


## Liang-Barsky: the (t_in, t_out) part of segment a-b inside [param rect],
## or (-1, -1) if it misses.
static func _clip_segment(a: Vector2, b: Vector2, rect: Rect2) -> Vector2:
	var delta: Vector2 = b - a
	var t_in: float = 0.0
	var t_out: float = 1.0
	var p: Array[float] = [-delta.x, delta.x, -delta.y, delta.y]
	var q: Array[float] = [a.x - rect.position.x, rect.end.x - a.x, a.y - rect.position.y, rect.end.y - a.y]
	for index: int in 4:
		if is_zero_approx(p[index]):
			if q[index] < 0.0:
				return Vector2(-1.0, -1.0)
			continue
		var t: float = q[index] / p[index]
		if p[index] < 0.0:
			t_in = maxf(t_in, t)
		else:
			t_out = minf(t_out, t)
		if t_in > t_out:
			return Vector2(-1.0, -1.0)
	return Vector2(t_in, t_out)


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
	if car.ghost_left <= 0.0 and _is_controlled(next_cell) and not _can_enter(car, next_cell, car.exit):
		return false
	var overshoot: float = car.distance - car.path_length()
	if car.queued_cell != CityGrid.NO_CELL:
		_leave_queue(car.queued_cell, car)
	if car.previous_cell != CityGrid.NO_CELL:
		_release_cell(car, car.previous_cell)
	car.previous_cell = car.cell
	car.previous_path = car.path
	car.previous_length = car.path_length()
	car.previous_lengths = car.lengths
	car.previous_key = car.path_key
	car.cell = next_cell
	car.entry = car.exit
	car.exit = car.next_exit if car.next_exit >= 0 and _is_exit_valid(next_cell, car.next_exit) else _plan_exit(car, next_cell, car.entry)
	car.cells_left -= 1
	car.appearing = false
	_begin_segment(car, false)
	car.distance = overshoot
	return true


## Sets the lane path for the car's current cell/entry/exit (cut at the
## kerb where it pulls in or out), books a shared cell and plans the next
## cell's exit.
func _begin_segment(car: Car, from_kerb: bool) -> void:
	car.leaving = not _lanes.has_road_towards(car.cell, car.exit)
	var into_kerb: bool = car.leaving and not _lanes.is_border_exit(car.cell, car.exit)
	car.path = RoadLanes.kerb_lane_path(car.entry, car.exit, _value("lane_offset"), from_kerb, into_kerb, PlaceholderArt.ROAD_CARRIAGEWAY_HALF_WIDTH)
	car.path_key = "%d_%d_%s_%s" % [car.entry, car.exit, from_kerb, into_kerb]
	car.lengths = _cumulative_lengths(car.path)
	car.distance = 0.0
	if _lanes.is_shared_cell(car.cell):
		_hold_cell(car, car.cell)
	elif _lanes.is_bend(car.cell):
		_join_bend(car, car.cell, car.entry)
	car.next_exit = -1 if car.leaving else _plan_exit(car, car.cell + CityGrid.NEIGHBOUR_OFFSETS[car.exit], car.exit)


## How to leave [param cell] (entered heading [param entry]): once the
## trip is over, into a building, out of town or into the end of a dead
## end; before that, a random road, keeping out of dead ends and not
## leaving town while there is another way. At a dead end: a driveway
## there, else straight on into the end (the car leaves).
func _plan_exit(car: Car, cell: Vector2i, entry: int) -> int:
	var leave_ways: Array[int] = _border_exits(cell)
	var options: Array[int] = _lanes.get_exit_options(cell, entry)
	if car.cells_left <= 0 or options.is_empty():
		for driveway: Dictionary in _driveways.get(cell, []):
			if _may_turn_off(cell, entry, int(driveway["direction"])):
				return int(driveway["direction"])
		if options.is_empty():
			return entry
		return _lanes.choose_exit(cell, entry, _rng.randf(), leave_ways)
	var avoided: Array[int] = leave_ways.duplicate()
	for direction: int in options:
		if _is_dead_end(cell + CityGrid.NEIGHBOUR_OFFSETS[direction]):
			avoided.append(direction)
	return _lanes.choose_exit(cell, entry, _rng.randf(), [], avoided)


## True if a car in [param cell] heading [param entry] may turn off into
## the driveway towards [param direction]. Out on the road it only turns
## right, into its own side: a left turn would cut across the oncoming
## lane. In a junction or dead end, which it has to itself, any side.
func _may_turn_off(cell: Vector2i, entry: int, direction: int) -> bool:
	if direction == RoadLanes.reverse(entry):
		return false
	return _lanes.is_shared_cell(cell) or RoadLanes.turn_kind(entry, direction) == RoadLanes.Turn.RIGHT


func _border_exits(cell: Vector2i) -> Array[int]:
	var exits: Array[int] = []
	for direction: int in RoadLanes.DIRECTION_COUNT:
		if _lanes.is_border_exit(cell, direction):
			exits.append(direction)
	return exits


## True if road [param cell] is a dead end (or a lone cell): no way on
## except back.
func _is_dead_end(cell: Vector2i) -> bool:
	if not _lanes.is_road(cell):
		return false
	var ways: int = 0
	for direction: int in RoadLanes.DIRECTION_COUNT:
		if _lanes.has_road_towards(cell, direction) or _lanes.is_border_exit(cell, direction):
			ways += 1
	return ways <= 1


## True if a car in [param cell] may leave heading [param direction]:
## onto a road, out of town, into a building's driveway, or into the
## closed end of a dead end.
func _is_exit_valid(cell: Vector2i, direction: int) -> bool:
	if _lanes.has_road_towards(cell, direction) or _lanes.is_border_exit(cell, direction):
		return true
	for driveway: Dictionary in _driveways.get(cell, []):
		if int(driveway["direction"]) == direction:
			return true
	return _lanes.get_exit_options(cell, direction).is_empty()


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


## True for road cells where cars take turns: junctions, dead ends, bends.
func _is_controlled(cell: Vector2i) -> bool:
	return _lanes.is_road(cell) and (_lanes.is_shared_cell(cell) or _lanes.is_bend(cell))


## True if [param car] may drive into controlled [param cell] heading
## [param heading]: nobody else has the junction / dead end, nobody is
## coming round the bend the other way.
func _can_enter(car: Car, cell: Vector2i, heading: int) -> bool:
	if _lanes.is_bend(cell):
		return not _meets_in_bend(cell, car, heading)
	return not _is_taken_by_other(cell, car)


func _book(car: Car, cell: Vector2i, heading: int) -> void:
	if _lanes.is_bend(cell):
		_join_bend(car, cell, heading)
	else:
		_hold_cell(car, cell)


func _is_taken_by_other(cell: Vector2i, car: Car) -> bool:
	var holder: Variant = _reserved.get(cell)
	return holder != null and holder != car


func _hold_cell(car: Car, cell: Vector2i) -> void:
	_reserved[cell] = car
	if not car.held.has(cell):
		car.held.append(cell)


func _release_cell(car: Car, cell: Vector2i) -> void:
	if cell == car.cell:
		return
	if _reserved.get(cell) == car:
		_reserved.erase(cell)
	_leave_bend(car, cell)
	car.held.erase(cell)


func _release(car: Car) -> void:
	for cell: Vector2i in car.held:
		if _reserved.get(cell) == car:
			_reserved.erase(cell)
		_leave_bend(car, cell)
	car.held.clear()
	if car.queued_cell != CityGrid.NO_CELL:
		_leave_queue(car.queued_cell, car)


## True if another car has been waiting for [param cell] longer than [param car].
func _waited_longer_than(cell: Vector2i, car: Car) -> bool:
	var queue: Dictionary = _queues.get(cell, {})
	var since: int = int(queue.get(car, Engine.get_process_frames() + 1))
	for other: Variant in queue:
		if other != car and int(queue[other]) < since:
			return true
	return false


func _join_queue(cell: Vector2i, car: Car, frame: int) -> void:
	if car.queued_cell == cell:
		return
	if car.queued_cell != CityGrid.NO_CELL:
		_leave_queue(car.queued_cell, car)
	if not _queues.has(cell):
		_queues[cell] = {}
	_queues[cell][car] = frame
	car.queued_cell = cell


func _leave_queue(cell: Vector2i, car: Car) -> void:
	var queue: Dictionary = _queues.get(cell, {})
	queue.erase(car)
	if queue.is_empty():
		_queues.erase(cell)
	if car.queued_cell == cell:
		car.queued_cell = CityGrid.NO_CELL


## True if [param car], entering bend [param cell] heading [param heading],
## would meet a car going round it the other way (the two lane curves
## run too close for car bodies on the turn).
func _meets_in_bend(cell: Vector2i, car: Car, heading: int) -> bool:
	var users: Dictionary = _bend_users.get(cell, {})
	for other: Variant in users:
		if other == car or int(users[other]) == heading:
			continue
		return true
	return false


func _join_bend(car: Car, cell: Vector2i, heading: int) -> void:
	if not _bend_users.has(cell):
		_bend_users[cell] = {}
	_bend_users[cell][car] = heading
	if not car.held.has(cell):
		car.held.append(cell)


func _leave_bend(car: Car, cell: Vector2i) -> void:
	var users: Dictionary = _bend_users.get(cell, {})
	users.erase(car)
	if users.is_empty():
		_bend_users.erase(cell)


# --- Appearing and leaving -----------------------------------------------------------

func _new_car() -> Car:
	var car: Car = Car.new()
	var trip: Array = _settings.get("trip_cells", DEFAULT_TRIP_CELLS)
	car.cells_left = _rng.randi_range(int(trip[0]), int(trip[1]))
	return car


## Pulls out of a random building or the end of a dead end, or drives in
## from the edge of town; with none available, fades in on a random road.
func _place_at_source(car: Car) -> bool:
	var sources: Array[Dictionary] = []
	for cell: Vector2i in _driveways:
		for driveway: Dictionary in _driveways[cell]:
			sources.append({"cell": cell, "direction": RoadLanes.reverse(int(driveway["direction"]))})
	sources.append_array(_lanes.get_border_entries())
	for cell: Vector2i in _lanes.get_cells():
		if _is_dead_end(cell):
			for direction: int in RoadLanes.DIRECTION_COUNT:
				if _lanes.has_road_towards(cell, direction):
					sources.append({"cell": cell, "direction": direction})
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
	if _reserved.has(cell) or _bend_users.has(cell):
		return false
	car.cell = cell
	car.entry = entry
	var from_kerb: bool = not _lanes.has_road_towards(cell, RoadLanes.reverse(entry)) \
		and not _lanes.is_border_exit(cell, RoadLanes.reverse(entry))
	car.exit = _plan_exit(car, cell, entry)
	var right: int = (entry + 1) % RoadLanes.DIRECTION_COUNT
	if from_kerb and not _lanes.is_shared_cell(cell) and _lanes.has_road_towards(cell, right):
		# Pulling out of a building onto the road: into the near lane only.
		car.exit = right
	var probe: PackedVector3Array = RoadLanes.kerb_lane_path(car.entry, car.exit, _value("lane_offset"), from_kerb, false, PlaceholderArt.ROAD_CARRIAGEWAY_HALF_WIDTH)
	var probe_lengths: PackedFloat32Array = _cumulative_lengths(probe)
	var start: Vector3 = _city_map.cell_to_world(cell) + _point_along(probe, probe_lengths, probe_lengths[probe_lengths.size() - 1] * progress)
	for other: Car in _cars:
		if other.position.distance_to(start) < SPAWN_CLEARANCE:
			return false
	_begin_segment(car, from_kerb)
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
	node.set_meta(&"style", style)
	node.mesh = PlaceholderArt.create_vehicle_mesh(style, _colours[_rng.randi_range(0, _colours.size() - 1)])
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if _cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


func _style_of(car: Car) -> String:
	return String(car.node.get_meta(&"style", PlaceholderArt.VEHICLE_CAR)) if car.node != null else PlaceholderArt.VEHICLE_CAR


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
	# Both wheels on the lane, the body between them and turned along the
	# line from rear to front: a long body follows a curve as a real one
	# does instead of swinging its tail (or nose) out across the next lane.
	var axle: float = car.length * AXLE_SHARE
	var front_wheels: Vector3 = _lane_point(car, car.distance + axle)
	var rear_wheels: Vector3 = _lane_point(car, car.distance - axle)
	var chord: Vector3 = front_wheels - rear_wheels
	chord.y = 0.0
	car.body_position = car.position
	if chord.length() > MIN_CHORD:
		car.forward = chord.normalized()
		car.body_position = (front_wheels + rear_wheels) / 2.0
		car.body_position.y = car.position.y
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
	car.node.transform = Transform3D(Basis(Vector3.UP, car.yaw).scaled(Vector3.ONE * grow), car.body_position)


## World point [param distance] along the car's lane, running on into
## the next cell's lane past the end and back into the previous cell's
## before the start (straight on where there is none).
func _lane_point(car: Car, distance: float) -> Vector3:
	var length: float = car.path_length()
	if distance > length and not car.leaving and car.next_exit >= 0:
		var next_cell: Vector2i = car.cell + CityGrid.NEIGHBOUR_OFFSETS[car.exit]
		var next_path: PackedVector3Array = RoadLanes.lane_path(car.exit, car.next_exit, _value("lane_offset"))
		var next_lengths: PackedFloat32Array = _lengths_of(next_path)
		return _city_map.cell_to_world(next_cell) + _point_along(next_path, next_lengths, distance - length)
	if distance < 0.0 and car.previous_cell != CityGrid.NO_CELL and car.previous_lengths.size() > 1:
		return _city_map.cell_to_world(car.previous_cell) + _point_along(car.previous_path, car.previous_lengths, car.previous_length + distance)
	var clamped: float = clampf(distance, 0.0, length)
	var local: Vector3 = _point_along(car.path, car.lengths, clamped)
	return _city_map.cell_to_world(car.cell) + local + _tangent_along(car.path, car.lengths, clamped) * (distance - clamped)


## Cumulative lengths of a shared lane path, cached by the path itself.
static func _lengths_of(path: PackedVector3Array) -> PackedFloat32Array:
	var key: int = hash(path)
	if not _lengths_cache.has(key):
		_lengths_cache[key] = _cumulative_lengths(path)
	return _lengths_cache[key]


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
