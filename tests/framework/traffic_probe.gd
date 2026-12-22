## Watches simulated [CarTraffic] the way a critical player would and notes
## everything that looks wrong - used by the smoke test
## (tests/test_traffic.gd) and the long sweeps (tools/traffic/traffic_sweep.gd).
##
## Each step every car is compared with the step before, through its real
## node: did it turn without driving, turn faster than its steering allows,
## point away from where it is going, jump, change size, touch another car,
## leave the road - and did any car appear or vanish where the (pretend)
## player was looking?
class_name TrafficProbe
extends RefCounted

## Tightest bend a car can take: heading change (radians) per world unit
## driven, and per second.
const MAX_TURN_PER_UNIT: float = 2.3
const MAX_TURN_PER_SECOND: float = 2.1
## Largest angle (radians) between where the car points and where its rear
## axle is moving.
const MAX_SIDESLIP: float = 0.06
## Movement below this is standing still / too short to measure an angle.
const STILL: float = 0.0005
const MEASURABLE: float = 0.01
## Moves longer than this in one step cut a corner short: no angle either.
const TOO_LONG: float = 0.2
## How far (world units) a body may lean over the kerb: hardly at all on the
## road, a bumper's width on the outside of a corner and in a three-point turn.
const KERB_TOLERANCE: float = 0.02
const CORNER_TOLERANCE: float = 0.1
const TURN_ROUND_TOLERANCE: float = 0.1001
const BAY_TOLERANCE: float = 0.1
## Bodies closer than this inside each other count as touching.
const TOUCH_TOLERANCE: float = 0.015

var traffic: CarTraffic
var walkways: Walkways
var lanes: RoadLanes
## Part of the map the pretend player looks at (world x, z).
var view: Rect2 = Rect2(0, 0, 0, 0)

## What went wrong (the first of each kind in words), and how often.
var problems: PackedStringArray = []
var counts: Dictionary = {}
## Largest values seen, and what the cars got up to (piece kind -> times
## driven, "parked" -> times a car arrived in a bay, ...).
var worst: Dictionary = {"turn_per_unit": 0.0, "turn_per_second": 0.0, "sideslip": 0.0, "jump": 0.0, "speed_change": 0.0, "over_kerb": 0.0}
var seen: Dictionary = {}

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _before: Dictionary = {}
var _frame: int = 1000
var _max_speed: float


## Sets traffic going on [param grid], filled as when the city opens.
func _init(grid: CityGrid, settings: Dictionary, random_seed: int, visible: Rect2 = Rect2(0, 0, 0, 0)) -> void:
	_rng.seed = random_seed
	view = visible
	_max_speed = float(settings.get("cruise_speed", CarTraffic.DEFAULTS["cruise_speed"]))
	traffic = CarTraffic.new()
	traffic.setup(settings, _rng, false, _can_see)
	use_map(grid)


## Changes the map under the traffic (as building or bulldozing does).
func use_map(grid: CityGrid) -> void:
	walkways = Walkways.new(grid, Walkways.settings_from_data())
	lanes = RoadLanes.from_grid(grid)
	traffic.set_lanes(lanes, walkways)


## Fills the town, then drives [param steps] steps of [param delta]
## seconds, sending a car off whenever fewer than [param driving] are out.
func run(steps: int, delta: float, driving: int, parked: int) -> void:
	if traffic.get_count() == 0:
		traffic.fill(driving, parked)
		_remember()
	for step: int in steps:
		_frame += 1
		traffic.step(delta, _frame)
		_check(delta)
		if step % 60 == 0:
			if traffic.get_driving_count() < driving:
				traffic.start_trip()
			traffic.keep_parked(parked)
		_check_newcomers()
		_remember()


## Frees the cars.
func finish() -> void:
	traffic.free()


func _can_see(point: Vector3, radius: float) -> bool:
	return view.has_area() and view.grow(radius).has_point(Vector2(point.x, point.z))


func _remember() -> void:
	_before.clear()
	for car: TrafficCar in traffic.get_cars():
		_before[car] = {"axle": car.axle, "yaw": car.node.transform.basis.get_euler().y, "at": car.node.position,
			"speed": car.speed, "state": car.state, "distance": car.distance, "length": car.path.length() if car.path != null else 0.0, "goal": car.goal,
			"scale": car.node.transform.basis.get_scale()}


func _note(kind: String, words: String) -> void:
	if not counts.has(kind):
		problems.append("%s: %s" % [kind, words])
	counts[kind] = int(counts.get(kind, 0)) + 1


func _check(delta: float) -> void:
	var here: Dictionary = {}
	for car: TrafficCar in traffic.get_cars():
		here[car] = true
		if not _before.has(car):
			continue
		_check_movement(car, _before[car], delta)
		if car.state == TrafficCar.State.DRIVING:
			_check_on_road(car)
	for car: TrafficCar in _before:
		if not here.has(car):
			_check_removal(_before[car])
	_check_touching()


func _check_movement(car: TrafficCar, before: Dictionary, delta: float) -> void:
	var words: String = "%s %s at %s, speed %.2f" % [car.style, TrafficCar.State.keys()[car.state], car.axle, car.speed]
	var moved: Vector2 = car.axle - (before["axle"] as Vector2)
	var turned: float = absf(angle_difference(float(before["yaw"]), car.node.transform.basis.get_euler().y))
	if moved.length() < STILL and turned > MAX_TURN_PER_UNIT * STILL + 0.0005:
		_note("turned on the spot", "%s turned %.4f" % [words, turned])
	if moved.length() > MEASURABLE and moved.length() < TOO_LONG:
		_keep_worst("turn_per_unit", turned / moved.length())
		if turned / moved.length() > MAX_TURN_PER_UNIT:
			_note("turned too tightly", "%s: %.2f per unit" % [words, turned / moved.length()])
		var slip: float = absf(angle_difference(atan2(moved.x, moved.y), (car.yaw + float(before["yaw"])) / 2.0)) \
			if absf(car.yaw - float(before["yaw"])) < 1.0 else absf(angle_difference(atan2(moved.x, moved.y), car.yaw))
		slip = minf(slip, PI - slip)  # Backing up in a three-point turn.
		_keep_worst("sideslip", slip)
		if slip > MAX_SIDESLIP:
			_note("not pointing along its path", "%s: %.3f rad off" % [words, slip])
	_keep_worst("turn_per_second", turned / delta)
	if turned / delta > MAX_TURN_PER_SECOND:
		_note("turned too fast", "%s: %.2f rad/s" % [words, turned / delta])
	var jump: float = car.node.position.distance_to(before["at"]) / delta
	_keep_worst("jump", jump)
	# The middle of the body swings a little wider than the rear axle.
	if jump > _max_speed * 1.25:
		_note("jumped", "%s: %.2f units/s" % [words, jump])
	if car.state == TrafficCar.State.DRIVING and int(before["state"]) == TrafficCar.State.DRIVING:
		_keep_worst("speed_change", absf(car.speed - float(before["speed"])) / delta)
	if not car.node.transform.basis.get_scale().is_equal_approx(before["scale"]):
		_note("changed size", words)
	if car.state == TrafficCar.State.PARKED and int(before["state"]) == TrafficCar.State.DRIVING:
		_count("parked")


func _check_on_road(car: TrafficCar) -> void:
	var piece: Dictionary = car.path.pieces[car.path.piece_index_at(car.distance)]
	var kind: int = piece["kind"]
	_count(DrivePath.Piece.keys()[kind])
	var allowed: float = KERB_TOLERANCE
	match kind:
		DrivePath.Piece.TO_TUNNEL, DrivePath.Piece.FROM_TUNNEL:
			return
		DrivePath.Piece.TURN:
			allowed = CORNER_TOLERANCE
		DrivePath.Piece.TURN_ROUND:
			allowed = TURN_ROUND_TOLERANCE
		DrivePath.Piece.BAY_IN, DrivePath.Piece.BAY_OUT:
			allowed = PlaceholderArt.BAY_OUTER - PlaceholderArt.ROAD_CARRIAGEWAY_HALF_WIDTH + BAY_TOLERANCE
	var side: Vector2 = Vector2(-car.forward.y, car.forward.x) * car.half_width
	for along: float in [-car.rear, 0.0, car.middle, car.front]:
		for corner: Vector2 in [car.axle + car.forward * along + side, car.axle + car.forward * along - side]:
			var over: float = _distance_off_road(corner)
			if allowed <= TURN_ROUND_TOLERANCE:
				_keep_worst("over_kerb", over)
			if over > allowed:
				_note("off the road", "%s: %.2f beyond the kerb (%s)" % [car.style, over, DrivePath.Piece.keys()[kind]])


## How far world [param point] is outside the carriageway.
func _distance_off_road(point: Vector2) -> float:
	var nearest: float = INF
	var around: Vector2i = walkways.point_to_cell(point)
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			var cell: Vector2i = around + Vector2i(dx, dy)
			if not walkways.is_road(cell):
				# A road out of town goes on outside the district.
				if dx == 0 and dy == 0 and not Rect2i(Vector2i.ZERO, walkways.size).has_point(cell):
					return 0.0
				continue
			for rect: Rect2 in walkways._carriage_rects(cell):
				var local: Vector2 = point - walkways.cell_centre(cell)
				nearest = minf(nearest, local.distance_to(local.clamp(rect.position, rect.end)))
	return nearest


func _check_removal(before: Dictionary) -> void:
	_count("removed")
	if int(before["state"]) == TrafficCar.State.FADING:
		return
	if int(before["state"]) == TrafficCar.State.DRIVING and int(before["goal"]) == TrafficCar.Goal.LEAVE_TOWN \
			and float(before["length"]) - float(before["distance"]) < 0.3:
		return  # Inside the tunnel.
	if _can_see(before["at"], 0.0):
		_note("vanished in view", "at %s" % before["at"])


func _check_newcomers() -> void:
	for car: TrafficCar in traffic.get_cars():
		if _before.has(car):
			continue
		_count("arrived")
		var from_tunnel: bool = car.path != null and int(car.path.pieces[0]["kind"]) == DrivePath.Piece.FROM_TUNNEL
		if not from_tunnel and _can_see(car.node.position, 0.0):
			_note("appeared in view", "at %s" % car.node.position)


func _check_touching() -> void:
	var cars: Array[TrafficCar] = traffic.get_cars()
	for index: int in cars.size():
		var car: TrafficCar = cars[index]
		for other_index: int in range(index + 1, cars.size()):
			var other: TrafficCar = cars[other_index]
			if car.axle.distance_squared_to(other.axle) < 9.0 and _do_touch(car, other):
				_note("touched", "%s %s and %s %s at %s" % [car.style, TrafficCar.State.keys()[car.state], other.style, TrafficCar.State.keys()[other.state], car.axle])


static func _do_touch(a: TrafficCar, b: TrafficCar) -> bool:
	var between: Vector2 = (b.axle + b.forward * b.middle) - (a.axle + a.forward * a.middle)
	for axis: Vector2 in [a.forward, a.forward.orthogonal(), b.forward, b.forward.orthogonal()]:
		var reach: float = 0.0
		for car: TrafficCar in [a, b]:
			reach += absf(car.forward.dot(axis)) * car.length / 2.0 + absf(car.forward.orthogonal().dot(axis)) * car.half_width
		if absf(between.dot(axis)) > reach - TOUCH_TOLERANCE:
			return false
	return true


func _count(what: String) -> void:
	seen[what] = int(seen.get(what, 0)) + 1


func _keep_worst(what: String, value: float) -> void:
	worst[what] = maxf(float(worst[what]), value)
