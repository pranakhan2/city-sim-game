## Cosmetic cars driving around the city's roads (part of [AmbientLife]).
##
## **Arriving and leaving.** Cars live in the town: they stand in kerbside
## bays near the buildings ([ParkingBays]), now and then one pulls out,
## drives to another bay and parks there. Where a road runs into the
## district edge, cars (and buses) also come from and go to out of town
## through a tunnel just outside it. So a car on screen never appears,
## vanishes or changes size; cars are only added or taken away
## - parked, in a bay nobody can see right now ([method keep_parked]);
## - inside a tunnel;
## - before the first frame when the city opens ([method fill]);
## - or, when the player bulldozes the road under one, by fading out fast.
## With neither bays nor a road out of town there are simply no cars.
##
## **Driving.** A trip is planned in one go as a [DrivePath]; a car only
## moves its distance along it, so it always points along the road and
## never turns on the spot. Speeds ease up and down: slower round corners,
## stopping gently. At a dead end only a short car can come back, with a
## slow three-point turn, and only if there is no other way to go anywhere.
##
## **Keeping tidy without physics:**
## - a car keeps [code]gap[/code] behind the car ahead on its own path and,
##   when that one is queuing, stops short of a zebra rather than on it;
## - junctions, dead ends and bends are booked ([JunctionBookings]), several
##   at once where there is no room to stop between them, and only once
##   there is room to drive out again;
## - it pulls out of a bay only into a gap in the traffic;
## - **zebra crossings** ([Walkways]): a car stops before the line for
##   anyone on or walking up to a crossing, marks crossings it is on or can
##   no longer stop for (people wait at the kerb for it), and after
##   [code]crossing_patience_seconds[/code] takes its turn (people not yet
##   on the crossing let it go). People are never in the carriageway
##   anywhere else, so cars never slow for them elsewhere.
## If a car has waited [code]give_up_wait_seconds[/code] behind others it
## ignores them for a moment, so traffic can never lock up for good
## (counted in [member stats]; it should never happen). Even then it stops
## for anyone on a zebra.
##
## Performance: one merged mesh per car (one draw call), no physics
## bodies, no per-car scripts: [method step] moves every car in one loop.
## Cars are never pickable (taps only test buildings, badges and family).
class_name CarTraffic
extends Node3D

## Longest stretch of time moved at once; longer frames (slow devices, high
## debug game speeds) are split up so stopping stays exact.
const MAX_STEP_SECONDS: float = 1.0 / 28.0
const MAX_STEPS_PER_FRAME: int = 16

## Slowest a car rolls when finishing a manoeuvre (else it would never
## quite arrive) and how close counts as arrived.
const CREEP_SPEED: float = 0.1
const ARRIVED_DISTANCE: float = 0.004
## The last stretch of stopping fades out: speed is at most this many times
## the distance left (per second).
const STOP_SOFTNESS: float = 5.0
## Below this speed a car counts as standing.
const STANDING_SPEED: float = 0.05
## The car ahead counts as queuing (keep zebras and junctions clear) below this speed.
const QUEUE_SPEED: float = 0.5
## Share of the car ahead's braking distance a following car counts on.
const LEADER_TRUST: float = 0.4

## How far before a busy junction or bend a waiting car's bumper stops:
## clear of the zebra at its mouth and of a bus swinging wide out of it.
const JUNCTION_STOP_MARGIN: float = 0.8
## A car books what is ahead once within its stopping distance plus this.
const BOOKING_LOOKAHEAD: float = 0.35
## A junction is free again once the tail is this far out of it.
const TAIL_CLEARANCE: float = 0.05
## Most junctions / bends in a row booked at once.
const MAX_BOOKED_AHEAD: int = 4

## Looking along the path for other cars: distance between looks, sideways
## room left between bodies, and other cars heading this much against us
## (dot product) are oncoming traffic in their own lane.
const LOOK_STEP: float = 0.25
const SIDE_CLEARANCE: float = 0.02
const ONCOMING_DOT: float = -0.3

## A car sets off from its bay only with this stretch of lane (behind and
## ahead of it) free.
const PULL_OUT_CLEAR: Vector2 = Vector2(-3.8, 2.8)

## A car counts as committed to a crossing (people wait) when its bumper is
## closer to it than its stopping distance plus this many seconds of
## driving plus this margin. Stopping for people it may brake this many
## times harder than usual; one that can't stop even so drives on (it was
## committed, so nobody should have stepped out).
const COMMIT_SECONDS: float = 0.12
const COMMIT_MARGIN: float = 0.06
const EMERGENCY_BRAKING: float = 2.5
const CAN_STOP_TOLERANCE: float = 0.04
## People on a zebra overhang it a little: a car treats this much either
## side of the stripes as part of the crossing.
const PERSON_CLEARANCE: float = 0.22

## Seconds a car that gave up waiting ignores what is in its way.
const IGNORE_OTHERS_SECONDS: float = 2.0
## Seconds a car whose road is gone waits to be out of view before it fades.
const STRANDED_SECONDS: float = 5.0
## Cars within this distance (world units) of the view count as visible.
const VIEW_MARGIN: float = 1.2
## Free road (centre to centre) needed to put a car on it / in a tunnel.
const PLACING_CLEARANCE: float = 3.0
## Tries at placing one car under way, and at finding a parked one a trip.
const PLACING_ATTEMPTS: int = 6
const TRIP_ATTEMPTS: int = 3
## Buses circling the town plan on when less than this is left of their path.
const CIRCULATE_LOOKAHEAD: float = 9.0

## Fallbacks when data/ambient.json "cars" lacks a value.
const DEFAULTS: Dictionary = {
	"lane_offset": 0.28, "cruise_speed": 2.4, "bay_speed": 1.0, "turn_round_speed": 0.5,
	"grip": 1.6, "acceleration": 1.6, "acceleration_build_up": 3.0, "braking": 2.6,
	"gap": 0.4, "crossing_stop_margin": 0.08, "crossing_patience_seconds": 2.0,
	"give_up_wait_seconds": 20.0, "gear_change_seconds": 0.35, "scale": 0.88,
	"out_of_town_share": 0.5,
}
const DEFAULT_PARK_SECONDS: Array = [15.0, 70.0]

## Counters for tools and benchmarks (since the game started):
## "ghost_through" - a car gave up waiting and drove through;
## "crossing_stops" - a car came to a stop for people at a crossing;
## "priority_turns" - a car waited long enough to take its turn;
## "faded" - a car faded out because the road under it was taken away.
static var stats: Dictionary = {"ghost_through": 0, "crossing_stops": 0, "priority_turns": 0, "faded": 0}

## Where a path of a given shape runs over a zebra (see [method _crossing_span]).
static var _span_cache: Dictionary = {}

var _settings: Dictionary = {}
var _rng: RandomNumberGenerator
var _cast_shadows: bool = false
## func(point: Vector3, radius: float) -> bool: can the player see it?
var _can_see: Callable

var _lanes: RoadLanes
var _walkways: Walkways
var _cars: Array[TrafficCar] = []
var _bookings: JunctionBookings = JunctionBookings.new()
## Bays by key, and which car stands in / has reserved each.
var _bays: Dictionary = {}
var _bay_cars: Dictionary = {}
## Loops of the road network (worked out when a bus first needs them).
var _endless: Dictionary = {}
var _endless_known: bool = false
## Bay key -> true if there is a way on from it without turning round.
var _way_on_known: Dictionary = {}

## Weighted style table and colours from data.
var _styles: Array[Dictionary] = []
var _colours: Array[Color] = []


## Wires the traffic up. [param settings] is data/ambient.json "cars";
## [param can_see] is [code]func(point: Vector3, radius: float) -> bool[/code]:
## whether the player could see something there (cars are only added and
## removed where they can't); an empty Callable means nothing is in view.
func setup(settings: Dictionary, rng: RandomNumberGenerator, cast_shadows: bool, can_see: Callable = Callable()) -> void:
	_settings = settings
	_rng = rng
	_cast_shadows = cast_shadows
	_can_see = can_see
	for entry: Variant in settings.get("styles", [{"style": PlaceholderArt.VEHICLE_CAR, "weight": 1}]):
		if entry is Dictionary:
			_styles.append(entry)
	for hex: Variant in settings.get("colours", ["#e9c46a"]):
		_colours.append(Color.from_string(String(hex), Color.WHITE))


## Takes the current roads, crossings and bays (after any map change).
## Trips over changed roads are planned anew from where the car is; a car
## whose bay is gone drives off; one whose road is gone under it fades.
func set_lanes(lanes: RoadLanes, walkways: Walkways) -> void:
	_lanes = lanes
	_walkways = walkways
	_endless_known = false
	_way_on_known.clear()
	_bays.clear()
	for bay: ParkingBays.Bay in walkways.get_parking_bays():
		_bays[bay.key()] = bay
	_bookings.clear()
	_bay_cars.clear()
	for car: TrafficCar in _cars:
		car.is_stuck = false
		car.waiting_crossing = -1
		car.priority_crossing = -1
		for bay: ParkingBays.Bay in [car.bay, car.leaving_bay]:
			if bay != null and _bays.has(bay.key()):
				_bay_cars[bay.key()] = car
	for car: TrafficCar in _cars:
		match car.state:
			TrafficCar.State.PARKED:
				if not _bays.has(car.bay.key()):
					_leave_lost_bay(car)
			TrafficCar.State.DRIVING, TrafficCar.State.STRANDED:
				_check_way(car)


## Number of cars, parked ones included.
func get_count() -> int:
	return _cars.size()


## Number of cars out on the road.
func get_driving_count() -> int:
	return _cars.size() - _count(TrafficCar.State.PARKED)


## Number of cars standing in a bay.
func get_parked_count() -> int:
	return _count(TrafficCar.State.PARKED)


## Number of parking bays right now.
func get_bay_count() -> int:
	return _bays.size()


## Current world positions of every car out on the road (sounds, tools).
func get_positions() -> Array[Vector3]:
	var positions: Array[Vector3] = []
	for car: TrafficCar in _cars:
		if car.state != TrafficCar.State.PARKED:
			positions.append(car.position)
	return positions


## Every car's footprint right now, for tools that check overlaps:
## {"position": Vector3, "forward": Vector3, "length": float, "width":
## float, "speed": float, "parked": bool} (world units, as drawn).
func get_footprints() -> Array[Dictionary]:
	var footprints: Array[Dictionary] = []
	for car: TrafficCar in _cars:
		footprints.append({"position": car.position, "forward": Vector3(car.forward.x, 0.0, car.forward.y),
			"length": car.length, "width": car.half_width * 2.0, "speed": car.speed,
			"parked": car.state == TrafficCar.State.PARKED})
	return footprints


## The cars themselves (tests and tools; read-only).
func get_cars() -> Array[TrafficCar]:
	return _cars


# --- Population --------------------------------------------------------------------------

## Fills the town as it opens, before anyone can see it: [param driving]
## cars already on their way and [param parked] ones in bays.
func fill(driving: int, parked: int) -> void:
	var free: Array[ParkingBays.Bay] = _free_bays()
	while get_parked_count() < parked and not free.is_empty():
		_add_parked(free.pop_at(_rng.randi_range(0, free.size() - 1)))
	for _attempt: int in driving * PLACING_ATTEMPTS:
		if get_driving_count() >= driving:
			break
		_add_under_way()


## Brings the number of parked cars closer to [param target] - one car at a
## time and only where the player can't see it happen.
func keep_parked(target: int) -> void:
	var parked: int = get_parked_count()
	for index: int in range(_cars.size() - 1, -1, -1):
		var car: TrafficCar = _cars[index]
		if car.state == TrafficCar.State.PARKED and (car.is_stuck or parked > target) and not _is_seen(car.position):
			_remove(car)
			return
	if parked >= target:
		return
	for bay: ParkingBays.Bay in _free_bays():
		var at: Vector2 = _parked_axle(bay)
		if not _is_seen(Vector3(at.x, 0.0, at.y)):
			_add_parked(bay)
			return


## Sets one more car going: a parked one pulls out, or one arrives from out
## of town. Returns false if there is none that could right now.
func start_trip() -> bool:
	if _lanes == null:
		return false
	var ways_in: Array[Dictionary] = _lanes.get_border_exits()
	if not ways_in.is_empty() and _rng.randf() < _value("out_of_town_share") and _arrive_from_out_of_town(ways_in):
		return true
	var ready: Array[TrafficCar] = []
	for car: TrafficCar in _cars:
		if car.state == TrafficCar.State.PARKED and car.parked_left <= 0.0 and not car.is_stuck:
			ready.append(car)
	for _attempt: int in TRIP_ATTEMPTS:
		if ready.is_empty():
			break
		if _set_off(ready.pop_at(_rng.randi_range(0, ready.size() - 1))):
			return true
	return not ways_in.is_empty() and _arrive_from_out_of_town(ways_in)


## Removes every car at once.
func clear() -> void:
	for car: TrafficCar in _cars:
		car.node.queue_free()
	_cars.clear()
	_bay_cars.clear()
	_bookings.clear()


func _count(state: TrafficCar.State) -> int:
	var count: int = 0
	for car: TrafficCar in _cars:
		if car.state == state:
			count += 1
	return count


func _is_seen(point: Vector3) -> bool:
	return _can_see.is_valid() and bool(_can_see.call(point, VIEW_MARGIN))


func _free_bays() -> Array[ParkingBays.Bay]:
	var free: Array[ParkingBays.Bay] = []
	for key: Vector3i in _bays:
		if not _bay_cars.has(key):
			free.append(_bays[key])
	return free


func _add_parked(bay: ParkingBays.Bay) -> void:
	var car: TrafficCar = _new_car(true, not _has_way_on(bay))
	car.bay = bay
	_bay_cars[bay.key()] = car
	_park(car)
	car.parked_left *= _rng.randf()  # Part of its stay is over already.
	_add(car)


## A car already driving somewhere on the network, at speed.
func _add_under_way() -> void:
	var cells: Array[Vector2i] = _lanes.get_cells()
	if cells.is_empty():
		return
	var car: TrafficCar = _new_car(false)
	var cell: Vector2i = cells[_rng.randi_range(0, cells.size() - 1)]
	var heading: int = _rng.randi_range(0, RoadLanes.DIRECTION_COUNT - 1)
	if not _lanes.is_straight(cell) or not _lanes.is_open_towards(cell, heading):
		return
	var path: DrivePath = DrivePath.new()
	if not _plan_on(car, path, RoadLanes.state(cell, heading)):
		return
	_start_path(car, path)
	car.distance = _rng.randf_range(0.0, path.length() * 0.6)
	_find_next_gear_change(car)
	car.read_pose()
	if not _is_open_road(car):
		_forget_bay(car)
		return
	car.speed = path.speed_limit_at(car.distance)
	_add(car)


## True if [param car] stands on a plain stretch of lane, clear of
## junctions, zebras and other cars.
func _is_open_road(car: TrafficCar) -> bool:
	var piece: Dictionary = car.path.pieces[car.path.piece_index_at(car.distance)]
	if int(piece["kind"]) != DrivePath.Piece.STRAIGHT:
		return false
	for zone: Dictionary in car.zones:
		if car.distance > float(zone["enter"]) - JUNCTION_STOP_MARGIN and car.distance < float(zone["exit"]):
			return false
	for crossing: Array in car.crossings:
		if car.distance > float(crossing[1]) - 1.0 and car.distance < float(crossing[2]):
			return false
	return _is_clear_of_cars(car.axle)


func _is_clear_of_cars(point: Vector2) -> bool:
	for other: TrafficCar in _cars:
		if other.state != TrafficCar.State.PARKED and other.axle.distance_to(point) < PLACING_CLEARANCE:
			return false
	return true


func _arrive_from_out_of_town(ways_in: Array[Dictionary]) -> bool:
	var way: Dictionary = ways_in[_rng.randi_range(0, ways_in.size() - 1)]
	var cell: Vector2i = way["cell"]
	var outside: Vector2i = cell + CityGrid.NEIGHBOUR_OFFSETS[int(way["direction"])]
	var inwards: int = RoadLanes.reverse(int(way["direction"]))
	var car: TrafficCar = _new_car(false)
	var path: DrivePath = DrivePath.new()
	_append_piece(path, DrivePath.Piece.FROM_TUNNEL, outside, inwards, inwards)
	if not _is_clear_of_cars(path.point_at(0.0)):
		return false
	if not _plan_on(car, path, RoadLanes.state(cell, inwards)):
		return false
	_start_path(car, path)
	car.speed = path.speed_limit_at(0.0)
	car.read_pose()
	_add(car)
	return true


## A parked car plans a trip and waits for a gap to pull out into.
func _set_off(car: TrafficCar) -> bool:
	var from: ParkingBays.Bay = car.bay
	var path: DrivePath = DrivePath.new()
	_append_piece(path, DrivePath.Piece.BAY_OUT, from.first, from.heading, from.heading)
	var next: Vector2i = from.second + CityGrid.NEIGHBOUR_OFFSETS[from.heading]
	if not _plan_on(car, path, RoadLanes.state(next, from.heading)):
		car.is_stuck = true  # Nowhere to go: swapped for another car out of view.
		return false
	car.leaving_bay = from
	_start_path(car, path)
	car.is_pulling_out = true
	car.speed = 0.0
	return true


## The car has arrived in its bay (or starts out there).
func _park(car: TrafficCar) -> void:
	car.state = TrafficCar.State.PARKED
	car.speed = 0.0
	car.acceleration = 0.0
	car.path = null
	car.crossings.clear()
	car.zones.clear()
	var stay: Array = _settings.get("park_seconds", DEFAULT_PARK_SECONDS)
	car.parked_left = _rng.randf_range(float(stay[0]), float(stay[1]))
	car.set_pose(_parked_axle(car.bay), DrivePath.yaw_of(car.bay.heading), PlaceholderArt.BAY_HEIGHT)
	if car.node != null:
		_draw_car(car)


func _parked_axle(bay: ParkingBays.Bay) -> Vector2:
	var middle: Vector2 = (_walkways.cell_centre(bay.first) + _walkways.cell_centre(bay.second)) / 2.0
	return middle + RoadLanes.direction_vector(bay.heading) * ParkingBays.PARKED_AXLE \
		+ RoadLanes.right_of(bay.heading) * ParkingBays.PARKED_OFFSET


## Gives up the bay reserved for the end of the trip.
func _forget_bay(car: TrafficCar) -> void:
	if car.bay != null and _bay_cars.get(car.bay.key()) == car and car.bay != car.leaving_bay:
		_bay_cars.erase(car.bay.key())
	car.bay = null


## Once out on the road, the bay the car stood in is free for others
## (unless it is coming back to it).
func _free_left_bay(car: TrafficCar) -> void:
	var left: ParkingBays.Bay = car.leaving_bay
	car.leaving_bay = null
	if _bay_cars.get(left.key()) == car and (car.bay == null or car.bay.key() != left.key()):
		_bay_cars.erase(left.key())


func _add(car: TrafficCar) -> void:
	car.node = _create_node(car)
	add_child(car.node)
	_draw_car(car)
	_cars.append(car)


func _remove(car: TrafficCar) -> void:
	_bookings.release_all(car)
	if car.leaving_bay != null:
		_free_left_bay(car)
	_forget_bay(car)
	car.node.queue_free()
	_cars.erase(car)


# --- Planning trips ----------------------------------------------------------------------

## Extends [param path] from [param from] to a destination picked for
## [param car]: a free bay (reserved for it), out of town, or - vehicles
## that don't park, with no road out - round and round. Turning round at a
## dead end only if nothing can be reached without. False if there is nowhere.
func _plan_on(car: TrafficCar, path: DrivePath, from: Vector3i) -> bool:
	for turning_round: bool in ([false, true] if car.can_turn_round else [false]):
		var came_from: Dictionary = _lanes.explore(from, turning_round)
		var destinations: Array[Vector3i] = _destinations(car, came_from)
		if not destinations.is_empty():
			var picked: Vector3i = destinations[_rng.randi_range(0, destinations.size() - 1)]
			_append_way(path, RoadLanes.trace(came_from, picked))
			_head_for(car, picked)
			path.finish(_value("braking") * 0.9, car.goal == TrafficCar.Goal.PARK)
			return true
	if car.can_park:
		return false
	return _plan_round_town(car, path, from)


## Where [param car] could go among the states reached in [param came_from].
func _destinations(car: TrafficCar, came_from: Dictionary) -> Array[Vector3i]:
	var found: Array[Vector3i] = []
	for way: Dictionary in _lanes.get_border_exits():
		var direction: int = way["direction"]
		var out: Vector3i = RoadLanes.state(way["cell"] + CityGrid.NEIGHBOUR_OFFSETS[direction], direction)
		if came_from.has(out):
			found.append(out)
	if not car.can_park:
		return found
	for bay: ParkingBays.Bay in _free_bays():
		if came_from.has(bay.key()) and (car.can_turn_round or _has_way_on(bay)):
			found.append(bay.key())
	# Nowhere else to go: a drive round the houses and back home.
	if found.is_empty() and car.state == TrafficCar.State.PARKED and car.bay != null \
			and _bays.has(car.bay.key()) and came_from.has(car.bay.key()):
		found.append(car.bay.key())
	return found


## Sets the car's goal for destination state [param picked] and reserves
## the bay there. (The bay a parked car stands in stays taken until it has
## pulled out: [member TrafficCar.leaving_bay].)
func _head_for(car: TrafficCar, picked: Vector3i) -> void:
	if car.state != TrafficCar.State.PARKED:
		_forget_bay(car)
	car.bay = _bays.get(picked)
	car.goal = TrafficCar.Goal.LEAVE_TOWN if car.bay == null else TrafficCar.Goal.PARK
	if car.bay != null:
		_bay_cars[picked] = car


## Appends the pieces along [param way]; its last state is a bay or out of town.
func _append_way(path: DrivePath, way: Array[Vector3i]) -> void:
	_append_cells(path, way)
	var last: Vector3i = way[way.size() - 1]
	var cell: Vector2i = Vector2i(last.x, last.y)
	var kind: DrivePath.Piece = DrivePath.Piece.BAY_IN if _bays.has(last) else DrivePath.Piece.TO_TUNNEL
	_append_piece(path, kind, cell, last.z, last.z)


## Appends the drive through every cell of [param way] but the last.
func _append_cells(path: DrivePath, way: Array[Vector3i]) -> void:
	for index: int in way.size() - 1:
		var entry: int = way[index].z
		var exit: int = way[index + 1].z
		var kind: DrivePath.Piece = DrivePath.Piece.TURN
		if exit == entry:
			kind = DrivePath.Piece.STRAIGHT
		elif exit == RoadLanes.reverse(entry):
			kind = DrivePath.Piece.TURN_ROUND
		_append_piece(path, kind, Vector2i(way[index].x, way[index].y), entry, exit)


func _append_piece(path: DrivePath, kind: DrivePath.Piece, cell: Vector2i, heading: int, exit: int) -> void:
	var cap: float = _value("cruise_speed")
	match kind:
		DrivePath.Piece.BAY_IN, DrivePath.Piece.BAY_OUT:
			cap = _value("bay_speed")
		DrivePath.Piece.TURN_ROUND:
			cap = _value("turn_round_speed")
	path.append(kind, cell, _walkways.cell_centre(cell), heading, exit, _value("lane_offset"), cap, _value("grip"))


## True if a vehicle that can't turn round gets away from [param bay] again:
## out of town, or round and round the loops of the road network.
func _has_way_on(bay: ParkingBays.Bay) -> bool:
	if not _way_on_known.has(bay.key()):
		var next: Vector2i = bay.second + CityGrid.NEIGHBOUR_OFFSETS[bay.heading]
		var reached: Dictionary = _lanes.explore(RoadLanes.state(next, bay.heading), false)
		_way_on_known[bay.key()] = reached.keys().any(func(state: Vector3i) -> bool:
			return _get_endless().has(state) or not _lanes.is_road(Vector2i(state.x, state.y)))
	return _way_on_known[bay.key()]


## The loops of the road network ([method RoadLanes.get_endless_states]).
func _get_endless() -> Dictionary:
	if not _endless_known:
		_endless = _lanes.get_endless_states()
		_endless_known = true
	return _endless


## A way to somewhere else on the loops of the road network.
func _plan_round_town(car: TrafficCar, path: DrivePath, from: Vector3i) -> bool:
	if not _get_endless().has(from):
		return false
	var came_from: Dictionary = _lanes.explore(from, false, _endless)
	var states: Array = came_from.keys()
	var way: Array[Vector3i] = RoadLanes.trace(came_from, states[_rng.randi_range(states.size() / 2, states.size() - 1)])
	if way.size() < 2:
		return false
	_append_cells(path, way)
	path.finish(_value("braking") * 0.9, false)
	car.goal = TrafficCar.Goal.CIRCULATE
	return true


## Gives [param car] its new [param path], from the beginning.
func _start_path(car: TrafficCar, path: DrivePath) -> void:
	car.path = path
	car.state = TrafficCar.State.DRIVING
	car.distance = 0.0
	car.next_gear_change = 0
	car.stop_at = INF
	car.waited = 0.0
	car.ignore_others_left = 0.0
	_survey_path(car)


## Notes the zebras and the junctions, dead ends and bends on the way.
func _survey_path(car: TrafficCar) -> void:
	car.crossings.clear()
	car.zones.clear()
	var pieces: Array[Dictionary] = car.path.pieces
	for index: int in pieces.size():
		var piece: Dictionary = pieces[index]
		var cell: Vector2i = piece["cell"]
		if _lanes.is_shared_cell(cell) or _lanes.is_bend(cell):
			car.zones.append({"cell": cell, "heading": int(piece["heading"]), "bend": _lanes.is_bend(cell),
				"enter": float(piece["start"]) - car.front, "exit": float(piece["end"]) + car.rear + TAIL_CLEARANCE})
		for id: int in _walkways.get_cell_crossings(cell):
			var span: Vector2 = _crossing_span(car, index, int(_walkways.get_crossing(id)["kind"]))
			if span.x > -INF:
				car.crossings.append([id, float(piece["start"]) + span.x, float(piece["start"]) + span.y])
	car.crossings.sort_custom(func(a: Array, b: Array) -> bool: return float(a[1]) < float(b[1]))


## Distances (from the start of piece [param index]) between which any part
## of the car's body is over a zebra of [param kind] in that piece's cell;
## (-INF, -INF) if never. The nose reaches it while the rear axle is still
## a cell back, so the pieces around count too. Cached per shape.
func _crossing_span(car: TrafficCar, index: int, kind: int) -> Vector2:
	var pieces: Array[Dictionary] = car.path.pieces
	var piece: Dictionary = pieces[index]
	var before: String = String(pieces[index - 1]["key"]) if index > 0 else ""
	var after: String = String(pieces[index + 1]["key"]) if index + 1 < pieces.size() else ""
	var key: String = "%s|%s|%s|%d|%.2f" % [before, piece["key"], after, kind, car.length]
	if _span_cache.has(key):
		return _span_cache[key]
	var zone: Rect2 = Walkways.crossing_zone(kind)
	zone = zone.grow_individual(0.0, PERSON_CLEARANCE, 0.0, PERSON_CLEARANCE) if kind % 2 == 0 \
		else zone.grow_individual(PERSON_CLEARANCE, 0.0, PERSON_CLEARANCE, 0.0)
	zone.position += _walkways.cell_centre(piece["cell"])
	var start: float = piece["start"]
	var span: Vector2 = car.path.span_over(zone, start - car.front - 0.2, float(piece["end"]) + car.rear + 0.2,
		car.front, car.rear, car.half_width, 0.04)
	span = Vector2(-INF, -INF) if span.x < 0.0 else span - Vector2(start, start)
	if index > 0 or start == 0.0:
		_span_cache[key] = span
	return span


# --- After a map change --------------------------------------------------------------------

## A parked car's bay is gone: drive off if the road is still there.
func _leave_lost_bay(car: TrafficCar) -> void:
	var bay: ParkingBays.Bay = car.bay
	if _lanes.is_open_towards(bay.first, bay.heading) and _lanes.is_open_towards(bay.second, bay.heading) and _set_off(car):
		return
	_fade_out(car)


## Checks a driving car's way over the changed roads: re-reads the zebras
## and junctions, plans on from the last stretch that is still fine, and
## strands the car if there is no way on.
func _check_way(car: TrafficCar) -> void:
	var current: int = car.path.piece_index_at(car.distance)
	if not _is_piece_there(car.path, current, true):
		_fade_out(car)
		return
	var broken: int = current + 1
	while broken < car.path.pieces.size() and _is_piece_there(car.path, broken, false):
		broken += 1
	var needs_plan: bool = broken < car.path.pieces.size() or car.state == TrafficCar.State.STRANDED
	if needs_plan and not _plan_around(car, current, broken - 1):
		_strand(car, broken - 1)
	_survey_path(car)
	_rebook(car)


## Plans another way from the end of one of the pieces the car can still
## drive ([param current] to [param last]), as far ahead as it needs to
## react in time. False if there is none.
func _plan_around(car: TrafficCar, current: int, last: int) -> bool:
	var reacting: float = car.distance + car.front + _stopping_distance(car) + 0.5
	var keep: int = clampi(car.path.piece_index_at(reacting), current, last)
	while keep >= current:
		var piece: Dictionary = car.path.pieces[keep]
		var exit: int = piece["exit"]
		var next: Vector2i = piece["cell"] + CityGrid.NEIGHBOUR_OFFSETS[exit]
		if int(piece["kind"]) == DrivePath.Piece.BAY_OUT:
			next += CityGrid.NEIGHBOUR_OFFSETS[exit]
		if int(piece["kind"]) != DrivePath.Piece.TO_TUNNEL and int(piece["kind"]) != DrivePath.Piece.BAY_IN and _lanes.is_road(next):
			var trial: DrivePath = DrivePath.new()
			if _plan_on(car, trial, RoadLanes.state(next, exit)):
				car.path.cut_after(keep)
				for step: Dictionary in trial.pieces:
					_append_piece(car.path, step["kind"], step["cell"], int(step["heading"]), int(step["exit"]))
				car.path.finish(_value("braking") * 0.9, car.goal == TrafficCar.Goal.PARK)
				car.state = TrafficCar.State.DRIVING
				car.stop_at = INF
				_find_next_gear_change(car)
				return true
		keep -= 1
	return false


## No way on: stop before the missing road and wait to be out of view.
func _strand(car: TrafficCar, last_piece: int) -> void:
	_forget_bay(car)
	car.path.cut_after(last_piece)
	car.path.finish(_value("braking") * 0.9, true)
	car.stop_at = car.path.length() - car.front
	if car.state != TrafficCar.State.STRANDED:
		car.state = TrafficCar.State.STRANDED
		car.fade_left = STRANDED_SECONDS
	_find_next_gear_change(car)


func _find_next_gear_change(car: TrafficCar) -> void:
	car.next_gear_change = 0
	while car.next_gear_change < car.path.gear_changes.size() and car.path.gear_changes[car.next_gear_change] <= car.distance:
		car.next_gear_change += 1


## True if piece [param index] can still be driven. The one the car is on
## already ([param is_current]) only needs its road.
func _is_piece_there(path: DrivePath, index: int, is_current: bool) -> bool:
	var piece: Dictionary = path.pieces[index]
	var cell: Vector2i = piece["cell"]
	var heading: int = piece["heading"]
	var exit: int = piece["exit"]
	match int(piece["kind"]):
		DrivePath.Piece.BAY_IN:
			return (is_current and _lanes.is_open_towards(cell, heading)) or _bays.has(RoadLanes.state(cell, heading))
		DrivePath.Piece.BAY_OUT:
			return _lanes.is_open_towards(cell, heading) and _lanes.is_open_towards(cell + CityGrid.NEIGHBOUR_OFFSETS[heading], heading)
		DrivePath.Piece.TO_TUNNEL:
			return _lanes.is_border_exit(cell - CityGrid.NEIGHBOUR_OFFSETS[heading], heading)
		DrivePath.Piece.FROM_TUNNEL:
			return _lanes.is_border_exit(cell + CityGrid.NEIGHBOUR_OFFSETS[heading], RoadLanes.reverse(heading))
		DrivePath.Piece.TURN_ROUND:
			return _lanes.is_open_towards(cell, exit) and (is_current or _lanes.is_dead_end(cell))
	return _lanes.is_open_towards(cell, exit)


## After a map change every booking is made again: what the car is in, and
## what it can no longer stop for.
func _rebook(car: TrafficCar) -> void:
	for zone: Dictionary in car.zones:
		if float(zone["exit"]) > car.distance and float(zone["enter"]) - _stopping_distance(car) < car.distance:
			_bookings.book(zone["cell"], car, int(zone["heading"]))


func _fade_out(car: TrafficCar) -> void:
	_bookings.release_all(car)
	if car.leaving_bay != null:
		_free_left_bay(car)
	_forget_bay(car)
	car.state = TrafficCar.State.FADING
	car.fade_left = ActorFade.SECONDS
	car.speed = 0.0
	ActorFade.begin(car.node)
	stats["faded"] = int(stats["faded"]) + 1


# --- Driving -----------------------------------------------------------------------------

## Moves every car by [param delta] seconds. [param frame] keys the
## right-of-way claims at zebras and must be the one the walkers use
## (tools that simulate faster than real time pass their own count).
func step(delta: float, frame: int = Engine.get_process_frames()) -> void:
	if _cars.is_empty() or delta <= 0.0:
		return
	var steps: int = clampi(ceili(delta / MAX_STEP_SECONDS), 1, MAX_STEPS_PER_FRAME)
	for _step: int in steps:
		_step_once(delta / steps, frame)
	for car: TrafficCar in _cars:
		if car.state != TrafficCar.State.PARKED:
			_draw_car(car)


func _step_once(delta: float, frame: int) -> void:
	for index: int in range(_cars.size() - 1, -1, -1):
		var car: TrafficCar = _cars[index]
		match car.state:
			TrafficCar.State.PARKED:
				car.parked_left -= delta
			TrafficCar.State.DRIVING:
				_drive(car, delta, frame)
				_check_arrival(car)
			TrafficCar.State.STRANDED:
				_drive(car, delta, frame)
				_wait_stranded(car, delta)
			TrafficCar.State.FADING:
				car.fade_left -= delta
				ActorFade.apply(car.node, car.fade_left / ActorFade.SECONDS)
				if car.fade_left <= 0.0:
					_remove(car)


func _check_arrival(car: TrafficCar) -> void:
	var left: float = car.path.length() - car.distance
	match car.goal:
		TrafficCar.Goal.PARK:
			if left <= ARRIVED_DISTANCE:
				if _bays.has(car.bay.key()):
					_park(car)
				else:
					_fade_out(car)  # The bay went while it was pulling in.
		TrafficCar.Goal.LEAVE_TOWN:
			if left <= ARRIVED_DISTANCE:
				_remove(car)
		TrafficCar.Goal.CIRCULATE:
			if left < CIRCULATE_LOOKAHEAD:
				_circulate_on(car)


## A bus that never parks plans its next stretch well before this one ends.
func _circulate_on(car: TrafficCar) -> void:
	car.path.trim_before(car.distance - CIRCULATE_LOOKAHEAD)
	var last: Dictionary = car.path.pieces[car.path.pieces.size() - 1]
	var exit: int = last["exit"]
	if _plan_on(car, car.path, RoadLanes.state(last["cell"] + CityGrid.NEIGHBOUR_OFFSETS[exit], exit)):
		_survey_path(car)
	else:
		_strand(car, car.path.pieces.size() - 1)


func _wait_stranded(car: TrafficCar, delta: float) -> void:
	if car.speed > STANDING_SPEED:
		return
	car.fade_left -= delta
	if not _is_seen(car.position):
		_remove(car)
	elif car.fade_left <= 0.0:
		_fade_out(car)


func _drive(car: TrafficCar, delta: float, frame: int) -> void:
	var crossing_limit: float = _crossing_limit(car, delta, frame)
	if car.gear_pause > 0.0:
		car.gear_pause -= delta
		return
	if car.is_pulling_out:
		if not _is_lane_clear(car):
			return
		car.is_pulling_out = false
	var allowed: float = maxf(car.path.speed_limit_at(car.distance), CREEP_SPEED)
	if car.stop_at < INF:
		allowed = minf(allowed, _stopping_speed(car.stop_at - car.distance))
	allowed = minf(allowed, crossing_limit)
	if car.ignore_others_left > 0.0:
		car.ignore_others_left -= delta
	else:
		var others_limit: float = minf(_leader_limit(car), _junction_limit(car))
		allowed = minf(allowed, others_limit)
		_count_waiting(car, others_limit, delta)
	_change_speed(car, allowed, delta)
	_advance(car, car.speed * delta)
	_leave_zones(car)
	if car.leaving_bay != null and car.distance > float(car.path.pieces[0]["end"]):
		_free_left_bay(car)


## Speed follows [param allowed]: acceleration builds up, braking is firm,
## and harder only for people who stepped out late.
func _change_speed(car: TrafficCar, allowed: float, delta: float) -> void:
	if allowed >= car.speed:
		car.acceleration = minf(car.acceleration + _value("acceleration_build_up") * delta, _value("acceleration"))
		car.speed = minf(car.speed + car.acceleration * delta, allowed)
		return
	car.acceleration = 0.0
	var braking: float = _value("braking") * (EMERGENCY_BRAKING if car.must_brake_hard else 1.3)
	car.speed = maxf(allowed, car.speed - braking * delta)


## Moves [param car] along its path, standing for a moment where it
## changes between forwards and reverse.
func _advance(car: TrafficCar, by: float) -> void:
	car.distance = minf(car.distance + by, car.path.length())
	if car.next_gear_change < car.path.gear_changes.size():
		var change: float = car.path.gear_changes[car.next_gear_change]
		if car.distance >= change - ARRIVED_DISTANCE:
			car.distance = minf(car.distance, change)
			car.next_gear_change += 1
			car.speed = 0.0
			car.acceleration = 0.0
			car.gear_pause = _value("gear_change_seconds")
	car.read_pose()


func _stopping_distance(car: TrafficCar) -> float:
	return car.speed * car.speed / (2.0 * _value("braking"))


## Highest speed from which a car still stops within [param room], easing
## off at the end.
func _stopping_speed(room: float) -> float:
	var left: float = maxf(room, 0.0)
	return minf(sqrt(2.0 * _value("braking") * left), STOP_SOFTNESS * left)


## Standing behind others for very long: ignore them for a moment.
func _count_waiting(car: TrafficCar, limit: float, delta: float) -> void:
	if limit > STANDING_SPEED or car.speed > STANDING_SPEED:
		car.waited = 0.0
		return
	car.waited += delta
	if car.waited >= _value("give_up_wait_seconds"):
		car.waited = 0.0
		car.ignore_others_left = IGNORE_OTHERS_SECONDS
		stats["ghost_through"] = int(stats["ghost_through"]) + 1


# --- Other cars --------------------------------------------------------------------------

## Highest speed that keeps [param car] behind the car ahead - and short of
## a zebra it would otherwise come to stand on.
func _leader_limit(car: TrafficCar) -> float:
	var bumper: float = car.distance + car.front
	var found: Dictionary = _find_leader(car, bumper, bumper + _stopping_distance(car) + _value("gap") + 1.0)
	if found.is_empty():
		return INF
	var room: float = float(found["at"]) - bumper - _value("gap")
	var leader: TrafficCar = found["car"]
	var stop: float = _stopping_speed(room)
	var limit: float = sqrt(stop * stop + LEADER_TRUST * leader.speed * leader.speed) if room > 0.0 else 0.0
	if leader.speed < QUEUE_SPEED:
		limit = minf(limit, _keep_crossings_clear(car, car.distance + maxf(room, 0.0)))
	return limit


## The first other car standing or driving on [param car]'s path between
## distances [param from] and [param to]: {"car", "at": where on the path
## its nearest point is}, or {} if the way is clear.
func _find_leader(car: TrafficCar, from: float, to: float) -> Dictionary:
	var others: Array[TrafficCar] = []
	var reach: float = to - car.distance + 2.0
	for other: TrafficCar in _cars:
		if other != car and other.state != TrafficCar.State.PARKED and not other.is_pulling_out \
				and other.axle.distance_squared_to(car.axle) < reach * reach:
			others.append(other)
	if others.is_empty():
		return {}
	var nearest: float = INF
	var leader: TrafficCar = null
	var look: float = from
	while look <= to + LOOK_STEP and leader == null:
		var at: Vector2 = car.path.point_at(look)
		var ahead: Vector2 = DrivePath.forward_of(car.path.heading_at(look))
		for other: TrafficCar in others:
			if other.forward.dot(ahead) < ONCOMING_DOT:
				continue
			var room: float = car.half_width + other.half_width + SIDE_CLEARANCE
			for point: Vector2 in other.body_points():
				var offset: Vector2 = point - at
				var along: float = offset.dot(ahead)
				if absf(along) > LOOK_STEP or absf(offset.cross(ahead)) > room:
					continue
				var bumper: float = look + along - other.half_width
				if bumper < nearest:
					nearest = bumper
					leader = other
		look += LOOK_STEP
	return {} if leader == null else {"car": leader, "at": nearest}


## If the car would come to rest (rear axle at [param stop]) with its body
## on a zebra, the speed to stop short of that zebra instead.
func _keep_crossings_clear(car: TrafficCar, stop: float) -> float:
	var margin: float = _value("crossing_stop_margin")
	for crossing: Array in car.crossings:
		var start: float = crossing[1]
		if car.distance <= start - margin and stop > start - margin and stop < float(crossing[2]):
			return _stopping_speed(start - margin - car.distance)
	return INF


## Highest speed that still stops before a junction / bend the car may not
## enter yet; books it when it is free, it is this car's turn, there is
## room to come out again and the car gets close. Where there is no room to
## stop before the next one, all are booked together or none.
func _junction_limit(car: TrafficCar) -> float:
	var first: int = 0
	while first < car.zones.size() and (float(car.zones[first]["exit"]) <= car.distance or _bookings.holds(car.zones[first]["cell"], car)):
		first += 1
	if first >= car.zones.size():
		return INF
	var to_stop: float = float(car.zones[first]["enter"]) - JUNCTION_STOP_MARGIN - car.distance
	if to_stop > _stopping_distance(car) + BOOKING_LOOKAHEAD:
		return INF
	var last: int = first
	while last + 1 < car.zones.size() and last - first + 1 < MAX_BOOKED_AHEAD \
			and float(car.zones[last + 1]["enter"]) - float(car.zones[last]["exit"]) < _value("gap") + JUNCTION_STOP_MARGIN:
		last += 1
	var cell: Vector2i = car.zones[first]["cell"]
	var could_go: bool = true
	for index: int in range(first, last + 1):
		var zone: Dictionary = car.zones[index]
		could_go = could_go and _bookings.is_free(zone["cell"], car, int(zone["heading"]), bool(zone["bend"]))
	could_go = could_go and _is_way_out_free(car, float(car.zones[last]["enter"]), float(car.zones[last]["exit"]))
	if not could_go or _bookings.is_someone_first(cell, car):
		_bookings.queue_up(cell, car, could_go)
		return _stopping_speed(to_stop)
	_bookings.leave_queue(cell, car)
	for index: int in range(first, last + 1):
		_bookings.book(car.zones[index]["cell"], car, int(car.zones[index]["heading"]))
	return INF


## True unless cars are queuing where [param car] would come out of the
## junction it enters at [param enter] and leaves at [param exit].
func _is_way_out_free(car: TrafficCar, enter: float, exit: float) -> bool:
	var found: Dictionary = _find_leader(car, enter + car.front, exit + car.front + _value("gap"))
	return found.is_empty() or (found["car"] as TrafficCar).speed > QUEUE_SPEED


func _leave_zones(car: TrafficCar) -> void:
	for index: int in car.zones.size():
		var zone: Dictionary = car.zones[index]
		if float(zone["enter"]) > car.distance:
			return
		if float(zone["exit"]) > car.distance or not _bookings.holds(zone["cell"], car):
			continue
		var comes_back: bool = false  # Round a block and through it again.
		for later: int in range(index + 1, car.zones.size()):
			var again: Dictionary = car.zones[later]
			comes_back = comes_back or (again["cell"] == zone["cell"] and float(again["enter"]) - _stopping_distance(car) < car.distance)
		if not comes_back:
			_bookings.release(zone["cell"], car)


## True if nobody is coming along the lane [param car] wants to pull out into.
func _is_lane_clear(car: TrafficCar) -> bool:
	var lane: Vector2 = car.axle + Vector2(car.forward.y, -car.forward.x) * (ParkingBays.PARKED_OFFSET - _value("lane_offset"))
	for other: TrafficCar in _cars:
		if other == car or other.state == TrafficCar.State.PARKED or other.is_pulling_out or other.forward.dot(car.forward) < 0.0:
			continue
		var offset: Vector2 = other.axle - lane
		var along: float = offset.dot(car.forward)
		if along > PULL_OUT_CLEAR.x and along < PULL_OUT_CLEAR.y and absf(offset.cross(car.forward)) < PlaceholderArt.ROAD_CARRIAGEWAY_HALF_WIDTH:
			return false
	return true


# --- Zebra crossings ---------------------------------------------------------------------

## Highest speed that still stops before a zebra someone is on or walking
## up to; marks crossings this car is on / can't stop for, and takes its
## turn after waiting long enough.
func _crossing_limit(car: TrafficCar, delta: float, frame: int) -> float:
	var stopping: float = _stopping_distance(car)
	var limit: float = INF
	var waiting_for: int = -1
	car.must_brake_hard = false
	for crossing: Array in car.crossings:
		var id: int = crossing[0]
		var start: float = crossing[1]
		if float(crossing[2]) < car.distance:
			if car.priority_crossing == id:
				car.priority_crossing = -1
			continue
		var room: float = start - _value("crossing_stop_margin") - car.distance
		if room > stopping + car.speed + 1.0:
			break
		if car.distance > start - CAN_STOP_TOLERANCE:
			_walkways.mark_car_committed(id, frame)
			continue
		var has_turn: bool = car.priority_crossing == id or car.ignore_others_left > 0.0
		var claimed: bool = _walkways.is_occupied(id, frame) or (_walkways.is_approached(id, frame) and not has_turn)
		if claimed and room >= stopping / EMERGENCY_BRAKING - CAN_STOP_TOLERANCE:
			limit = minf(limit, _stopping_speed(room))
			waiting_for = id if waiting_for < 0 else waiting_for
			car.must_brake_hard = car.must_brake_hard or room < stopping
			continue
		if room < stopping + car.speed * COMMIT_SECONDS + COMMIT_MARGIN:
			_walkways.mark_car_committed(id, frame)
		if car.priority_crossing == id:
			_walkways.assert_car_priority(id, frame)
	_count_crossing_wait(car, delta, waiting_for, frame)
	return limit


## Counts how long the car has been stopped for one crossing; past the
## patience it takes its turn (people still on the zebra finish first).
func _count_crossing_wait(car: TrafficCar, delta: float, waiting_for: int, frame: int) -> void:
	if waiting_for != car.waiting_crossing:
		car.waiting_crossing = waiting_for
		car.crossing_wait = 0.0
	if waiting_for < 0 or car.speed > STANDING_SPEED:
		return
	if car.crossing_wait == 0.0:
		stats["crossing_stops"] = int(stats["crossing_stops"]) + 1
	car.crossing_wait += delta
	if car.crossing_wait >= _value("crossing_patience_seconds"):
		if car.priority_crossing != waiting_for:
			stats["priority_turns"] = int(stats["priority_turns"]) + 1
		car.priority_crossing = waiting_for
		_walkways.assert_car_priority(waiting_for, frame)


# --- Drawing -----------------------------------------------------------------------

## A new vehicle; only styles that park if [param must_park], and that can
## turn round if [param must_turn_round].
func _new_car(must_park: bool, must_turn_round: bool = false) -> TrafficCar:
	var entry: Dictionary = _pick_style(must_park, must_turn_round)
	var car: TrafficCar = TrafficCar.new()
	car.style = String(entry.get("style", PlaceholderArt.VEHICLE_CAR))
	car.can_park = bool(entry.get("parks", true))
	car.can_turn_round = bool(entry.get("turns_round", true))
	var scale_factor: float = _value("scale")
	car.length = PlaceholderArt.get_vehicle_length(car.style) * scale_factor
	car.half_width = PlaceholderArt.get_vehicle_width(car.style) * scale_factor / 2.0
	car.middle = car.length * float(entry.get("pivot", PlaceholderArt.VEHICLE_AXLE_SHARE))
	car.front = car.middle + car.length / 2.0
	car.rear = car.length / 2.0 - car.middle
	return car


func _create_node(car: TrafficCar) -> MeshInstance3D:
	var node: MeshInstance3D = MeshInstance3D.new()
	node.name = "Car"
	node.mesh = PlaceholderArt.create_vehicle_mesh(car.style, _colours[_rng.randi_range(0, _colours.size() - 1)])
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if _cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


func _pick_style(must_park: bool, must_turn_round: bool) -> Dictionary:
	var entries: Array[Dictionary] = []
	var total: float = 0.0
	for entry: Dictionary in _styles:
		var fits: bool = (not must_park or bool(entry.get("parks", true))) \
			and (not must_turn_round or bool(entry.get("turns_round", true)))
		if fits:
			entries.append(entry)
			total += float(entry.get("weight", 1.0))
	var pick: float = _rng.randf() * total
	for entry: Dictionary in entries:
		pick -= float(entry.get("weight", 1.0))
		if pick < 0.0:
			return entry
	return {}


## Places the car's node: always the same size, turned the way it drives.
func _draw_car(car: TrafficCar) -> void:
	car.node.transform = Transform3D(Basis(Vector3.UP, car.yaw).scaled(Vector3.ONE * _value("scale")), car.position)


func _value(key: String) -> float:
	return float(_settings.get(key, DEFAULTS[key]))
