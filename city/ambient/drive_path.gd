## The exact line one ambient car drives, from where it sets off to where it
## stops - no nodes, no autoloads, so the geometry is smoke-tested
## (tests/test_traffic.gd). [CarTraffic] only ever moves a car by raising
## its distance along its path; where the car is and which way it points
## are read off the path here.
##
## Why a whole path instead of steering frame by frame: a point on the path
## is where the car's REAR AXLE is, and the heading there is the path's own
## tangent. So, by construction, a car always points where it is going,
## pivots about its rear axle, turns no faster than its speed times the
## path's curvature, and - because pose depends on distance alone - never
## turns while it stands still, whatever the frame rate or game speed.
##
## A path is a row of pieces, each fitted to the road grid (see
## [RoadLanes] for directions): straight through a cell, a right or left
## turn (steering eased in and out), a **three-point turn** at a dead end
## (the road is too narrow to swing round in one go, so the car noses in,
## backs up and drives off, never leaving the road), pulling **out of** and
## **into** a kerbside bay ([ParkingBays]) and the stretch between the
## district edge and the tunnel out of town. Each sample also has a gear
## (reverse during the middle of a three-point turn), a height (bays are
## level with the pavement) and a speed limit: slow for tight curves, slowing
## down in good time ([method finish]).
class_name DrivePath
extends RefCounted

## Kinds of piece ("kind" of an entry in [member pieces]).
enum Piece { STRAIGHT, TURN, TURN_ROUND, BAY_OUT, BAY_IN, FROM_TUNNEL, TO_TUNNEL }

const HALF_CELL: float = PlaceholderArt.CELL_SIZE / 2.0
## Distance between samples on straights and curves.
const STRAIGHT_STEP: float = 0.25
const CURVE_SAMPLES: int = 28
## Shares of a turn spent winding the steering on and off again. Winding
## off takes longer in right turns: they start a little later, so the
## inside of the car stays clear of the kerb.
const STEER_ON_SHARE: float = 0.2
const STEER_OFF_SHARE: float = 0.45

## Three-point turn at a dead end, solved so a short car stays within the
## carriageway and comes out in its own lane: where along the cell it
## starts, the radius and heading change of the first (forwards) and second
## (backwards) arcs. The third arc's radius follows from those.
const TURN_ROUND_START: float = -0.48
const TURN_ROUND_FIRST_RADIUS: float = 0.62
const TURN_ROUND_FIRST_ANGLE: float = deg_to_rad(56.0)
const TURN_ROUND_BACK_RADIUS: float = 0.66
const TURN_ROUND_BACK_ANGLE: float = deg_to_rad(99.0)

## Height of the asphalt cars drive on.
const ROAD_Y: float = PlaceholderArt.ROAD_HEIGHT

## Samples of a piece in its own frame.
class Shape:
	extends RefCounted
	## x = to the right of, y = ahead of the first cell's centre (seen when entering).
	var points: PackedVector2Array = []
	## Radians turned to the right so far.
	var turns: PackedFloat32Array = []
	var curvatures: PackedFloat32Array = []
	## Height above the road.
	var lifts: PackedFloat32Array = []
	var gears: PackedInt32Array = []

	func add(point: Vector2, turned: float, curvature: float, gear: int = 1, lift: float = 0.0) -> void:
		points.append(point)
		turns.append(turned)
		curvatures.append(curvature)
		gears.append(gear)
		lifts.append(lift)

## Piece shapes, cached (shared by every path: read only - packed arrays are
## passed by reference, so changing one here would bend every car's lane).
static var _shapes: Dictionary = {}

## Samples: rear-axle position (world x, z), heading (radians about +y,
## 0 = +z, continuous - never wrapped), height, gear of the stretch
## arriving at the sample (1 forwards, -1 backwards), distance driven.
var points: PackedVector2Array = []
var headings: PackedFloat32Array = []
var heights: PackedFloat32Array = []
var gears: PackedInt32Array = []
var distances: PackedFloat32Array = []
## Square of the highest speed at each sample (squares, because a steady
## braking distance is a straight line in them).
var limits_squared: PackedFloat32Array = []
## Highest speed squared from the shape alone, before braking for what is ahead.
var _caps_squared: PackedFloat32Array = []

## What the path is made of, in order: {"kind": Piece, "cell": Vector2i
## (the first cell it runs through), "heading": int (direction entered
## with), "exit": int (direction left with), "start": float, "end": float
## (distances), "key": String (same key = same shape)}.
var pieces: Array[Dictionary] = []

## Distances at which the car changes between forwards and reverse.
var gear_changes: PackedFloat32Array = []


## Total length driven.
func length() -> float:
	return distances[distances.size() - 1] if not distances.is_empty() else 0.0


# --- Building --------------------------------------------------------------------------

## Adds a piece starting in [param cell] (centre at world [param centre]),
## entered heading [param heading] and left heading [param exit], in a lane
## [param lane_offset] right of the centre line. [param speed_cap] limits
## the speed on it and [param grip] is the sideways acceleration allowed in
## curves. Call [method finish] after the last one.
func append(kind: Piece, cell: Vector2i, centre: Vector2, heading: int, exit: int, lane_offset: float, speed_cap: float, grip: float) -> void:
	var shape: Shape = _shape(kind, heading, exit, lane_offset)
	var forward: Vector2 = RoadLanes.direction_vector(heading)
	var right: Vector2 = RoadLanes.right_of(heading)
	var base_yaw: float = yaw_of(heading)
	if not headings.is_empty():
		# Same direction, counted on from the heading so far: no jump by a full turn.
		var last: float = headings[headings.size() - 1]
		base_yaw = last + angle_difference(last, base_yaw)
	var start: float = length()
	var first: int = 0 if points.is_empty() else 1  # Pieces share their joint.
	for index: int in range(first, shape.points.size()):
		var at: Vector2 = centre + right * shape.points[index].x + forward * shape.points[index].y
		var travelled: float = points[points.size() - 1].distance_to(at) if not points.is_empty() else 0.0
		if not gears.is_empty() and shape.gears[index] != gears[gears.size() - 1]:
			gear_changes.append(length())
			_caps_squared[_caps_squared.size() - 1] = 0.0
		distances.append(length() + travelled)
		points.append(at)
		headings.append(base_yaw - shape.turns[index])
		heights.append(ROAD_Y + shape.lifts[index])
		gears.append(shape.gears[index])
		_caps_squared.append(minf(speed_cap * speed_cap, grip / maxf(shape.curvatures[index], 0.001)))
	pieces.append({"kind": kind, "cell": cell, "heading": heading, "exit": exit,
		"start": start, "end": length(), "key": "%d_%d_%d" % [kind, heading, exit]})


## Works out the speed limits: the car may brake at [param braking] and
## ends at a standstill if [param stops_at_end].
func finish(braking: float, stops_at_end: bool) -> void:
	var count: int = points.size()
	limits_squared.resize(count)
	var ahead: float = 0.0 if stops_at_end else INF
	for index: int in range(count - 1, -1, -1):
		if index < count - 1:
			ahead += 2.0 * braking * (distances[index + 1] - distances[index])
		ahead = minf(ahead, _caps_squared[index])
		limits_squared[index] = ahead


## Drops every piece after index [param last] (to drive another way from
## there), then [method append] and [method finish] again.
func cut_after(last: int) -> void:
	var end: float = float(pieces[last]["end"])
	pieces = pieces.slice(0, last + 1)
	var keep: int = 0
	while keep < distances.size() and distances[keep] <= end + 0.0001:
		keep += 1
	_keep_range(0, keep)


## Forgets the pieces driven more than [param margin] ago (cars that
## drive round and round would otherwise grow an endless path). Distances
## stay as they are.
func trim_before(distance: float) -> void:
	var first: int = 0
	while first < pieces.size() - 1 and float(pieces[first]["end"]) < distance:
		first += 1
	if first == 0:
		return
	var start: float = float(pieces[first]["start"])
	pieces = pieces.slice(first)
	var from: int = 0
	while distances[from] < start - 0.0001:
		from += 1
	_keep_range(from, distances.size())


# --- Reading ---------------------------------------------------------------------------

## Rear-axle position (world x, z) at [param distance].
func point_at(distance: float) -> Vector2:
	var index: int = _segment(distance)
	return points[index].lerp(points[index + 1], _share(index, distance))


## Heading (radians about +y, 0 = +z) at [param distance].
func heading_at(distance: float) -> float:
	var index: int = _segment(distance)
	return lerpf(headings[index], headings[index + 1], _share(index, distance))


## Height of the ground under the car at [param distance].
func height_at(distance: float) -> float:
	var index: int = _segment(distance)
	return lerpf(heights[index], heights[index + 1], _share(index, distance))


## Highest speed allowed at [param distance].
func speed_limit_at(distance: float) -> float:
	var index: int = _segment(distance)
	return sqrt(maxf(lerpf(limits_squared[index], limits_squared[index + 1], _share(index, distance)), 0.0))


## Index into [member pieces] of the piece at [param distance].
func piece_index_at(distance: float) -> int:
	for index: int in pieces.size():
		if distance <= float(pieces[index]["end"]):
			return index
	return pieces.size() - 1


## Distances from which until which a car with its front bumper
## [param front] ahead of the rear axle, its rear bumper [param rear]
## behind it and [param half_width] either side touches [param zone]
## (world x, z), searched between [param from] and [param to].
## Vector2(-1, -1) if it never does.
func span_over(zone: Rect2, from: float, to: float, front: float, rear: float, half_width: float, step: float) -> Vector2:
	var span: Vector2 = Vector2(-1.0, -1.0)
	var at: float = maxf(from, 0.0)
	var last: float = minf(to, length())
	while at <= last:
		if body_touches(zone, point_at(at), heading_at(at), front, rear, half_width):
			if span.x < 0.0:
				span.x = at
			span.y = at
		at += step
	return span


## True if a car body (rear axle at [param axle], pointing [param yaw])
## overlaps the axis-aligned [param zone]: separating-axis test.
static func body_touches(zone: Rect2, axle: Vector2, yaw: float, front: float, rear: float, half_width: float) -> bool:
	var forward: Vector2 = forward_of(yaw)
	var side: Vector2 = Vector2(-forward.y, forward.x)
	var middle: Vector2 = axle + forward * (front - rear) / 2.0
	var half_length: float = (front + rear) / 2.0
	var offset: Vector2 = zone.get_center() - middle
	var half: Vector2 = zone.size / 2.0
	if absf(offset.x) > half.x + absf(forward.x) * half_length + absf(side.x) * half_width:
		return false
	if absf(offset.y) > half.y + absf(forward.y) * half_length + absf(side.y) * half_width:
		return false
	if absf(offset.dot(forward)) > half_length + absf(forward.x) * half.x + absf(forward.y) * half.y:
		return false
	return absf(offset.dot(side)) <= half_width + absf(side.x) * half.x + absf(side.y) * half.y


## Heading angle of a grid direction (radians about +y, 0 = +z).
static func yaw_of(direction: int) -> float:
	var forward: Vector2 = RoadLanes.direction_vector(direction)
	return atan2(forward.x, forward.y)


## World (x, z) unit vector of heading [param yaw].
static func forward_of(yaw: float) -> Vector2:
	return Vector2(sin(yaw), cos(yaw))


# --- Shapes ------------------------------------------------------------------------------

## The samples of a piece (depends only on how it turns, not on where).
static func _shape(kind: Piece, heading: int, exit: int, lane_offset: float) -> Shape:
	var turn: int = RoadLanes.turn_kind(heading, exit)
	var key: String = "%d_%d_%.3f" % [kind, turn, lane_offset]
	if _shapes.has(key):
		return _shapes[key]
	var shape: Shape = Shape.new()
	var tunnel: float = PlaceholderArt.TUNNEL_DISTANCE + PlaceholderArt.TUNNEL_HIDDEN_LENGTH
	match kind:
		Piece.STRAIGHT:
			_add_line(shape, lane_offset, -HALF_CELL, HALF_CELL, 0.0)
		Piece.TURN:
			_add_corner(shape, lane_offset, 1.0 if turn == RoadLanes.Turn.RIGHT else -1.0)
		Piece.TURN_ROUND:
			_add_turn_round(shape, lane_offset)
		Piece.BAY_IN:
			_add_lane_shift(shape, lane_offset, ParkingBays.PARKED_OFFSET, -HALF_CELL, HALF_CELL + ParkingBays.PARKED_AXLE, true)
		Piece.BAY_OUT:
			_add_lane_shift(shape, ParkingBays.PARKED_OFFSET, lane_offset, HALF_CELL + ParkingBays.PARKED_AXLE, HALF_CELL * 3.0, false)
		Piece.TO_TUNNEL:
			_add_line(shape, lane_offset, -HALF_CELL, tunnel - HALF_CELL, 0.0)
		Piece.FROM_TUNNEL:
			_add_line(shape, lane_offset, HALF_CELL - tunnel, HALF_CELL, 0.0)
	_shapes[key] = shape
	return shape


## Straight ahead in the lane from [param from] to [param to].
static func _add_line(shape: Shape, right: float, from: float, to: float, turned: float) -> void:
	var direction: float = signf(to - from)
	var steps: int = maxi(1, ceili(absf(to - from) / STRAIGHT_STEP))
	for step: int in steps + 1:
		shape.add(Vector2(right, from + direction * absf(to - from) * step / steps), turned, 0.0)


## A 90-degree turn between the two lane lines ([param side] 1 = right,
## -1 = left): the steering winds on, holds and winds off, so the car
## leans into the corner and out of it instead of snapping round an arc.
static func _add_corner(shape: Shape, lane_offset: float, side: float) -> void:
	var reach: float = HALF_CELL - side * lane_offset
	var off: float = STEER_OFF_SHARE if side > 0.0 else STEER_ON_SHARE
	var steering: PackedFloat32Array = []
	var total: float = 0.0
	for step: int in CURVE_SAMPLES:
		var share: float = (step + 0.5) / CURVE_SAMPLES
		var wound: float = minf(minf(share / STEER_ON_SHARE, (1.0 - share) / off), 1.0)
		steering.append(wound)
		total += wound
	# Drive it once at unit speed, then scale so it ends on the exit lane.
	var turned: float = 0.0
	var at: Vector2 = Vector2.ZERO
	var unit: PackedVector2Array = [Vector2.ZERO]
	var angles: PackedFloat32Array = [0.0]
	for step: int in CURVE_SAMPLES:
		var change: float = steering[step] / total * PI / 2.0
		var middle: float = turned + change / 2.0
		at += Vector2(sin(middle), cos(middle)) / CURVE_SAMPLES
		turned += change
		unit.append(at)
		angles.append(turned)
	var scale: float = reach / at.x
	# Straight on until the turn has to begin, to come out in the exit lane.
	var begin: float = -side * lane_offset - at.y * scale
	if begin > -HALF_CELL + 0.01:
		_add_line(shape, lane_offset, -HALF_CELL, begin, 0.0)
	else:
		shape.add(Vector2(lane_offset, -HALF_CELL), 0.0, 0.0)
	for step: int in range(1, CURVE_SAMPLES + 1):
		var wound: float = steering[mini(step, CURVE_SAMPLES - 1)] / total * PI / 2.0 * CURVE_SAMPLES / scale
		shape.add(Vector2(lane_offset + side * unit[step].x * scale, begin + unit[step].y * scale), side * angles[step], wound)


## Nose in to the left, back up to the right, drive off: see the constants.
static func _add_turn_round(shape: Shape, lane_offset: float) -> void:
	_add_line(shape, lane_offset, -HALF_CELL, TURN_ROUND_START, 0.0)
	var at: Vector2 = _add_arc(shape, Vector2(lane_offset, TURN_ROUND_START), 0.0, TURN_ROUND_FIRST_ANGLE, TURN_ROUND_FIRST_RADIUS, 1)
	at = _add_arc(shape, at, TURN_ROUND_FIRST_ANGLE, TURN_ROUND_BACK_ANGLE, TURN_ROUND_BACK_RADIUS, -1)
	# The radius that brings it out exactly in the lane going back.
	var last_radius: float = (at.x + lane_offset) / (1.0 + cos(TURN_ROUND_BACK_ANGLE))
	at = _add_arc(shape, at, TURN_ROUND_BACK_ANGLE, PI, last_radius, 1)
	shape.add(Vector2(-lane_offset, -HALF_CELL), -PI, 0.0)


## An arc turning left from heading [param from] to [param to] (radians to
## the left), driven in [param gear]. Returns where it ends.
static func _add_arc(shape: Shape, start: Vector2, from: float, to: float, radius: float, gear: int) -> Vector2:
	var at: Vector2 = start
	for step: int in range(1, CURVE_SAMPLES + 1):
		var angle: float = lerpf(from, to, float(step) / CURVE_SAMPLES)
		at = start + Vector2(cos(angle) - cos(from), sin(angle) - sin(from)) * radius * gear
		shape.add(at, -angle, 1.0 / radius, gear)
	return at


## Moving sideways while driving forwards (into or out of a bay): most of
## the shift comes early, so the nose does not swing out past the bay.
static func _add_lane_shift(shape: Shape, from_right: float, to_right: float, from: float, to: float, into_bay: bool) -> void:
	var span: float = to - from
	var shift: float = to_right - from_right
	for step: int in CURVE_SAMPLES + 1:
		var share: float = float(step) / CURVE_SAMPLES
		var moved: float = share * share * (6.0 - 8.0 * share + 3.0 * share * share)
		var slope: float = 12.0 * share * (1.0 - share) * (1.0 - share) * shift / span
		var bend: float = absf((12.0 - 48.0 * share + 36.0 * share * share) * shift / (span * span)) / pow(1.0 + slope * slope, 1.5)
		var lift: float = (moved if into_bay else 1.0 - moved) * (PlaceholderArt.BAY_HEIGHT - PlaceholderArt.ROAD_HEIGHT)
		shape.add(Vector2(from_right + shift * moved, from + span * share), atan(slope), bend, 1, lift)


# --- Internals ---------------------------------------------------------------------------

func _keep_range(from: int, to: int) -> void:
	points = points.slice(from, to)
	headings = headings.slice(from, to)
	heights = heights.slice(from, to)
	gears = gears.slice(from, to)
	distances = distances.slice(from, to)
	_caps_squared = _caps_squared.slice(from, to)
	limits_squared = limits_squared.slice(from, to)
	var changes: PackedFloat32Array = []
	for change: float in gear_changes:
		if change >= distances[0] and change <= length():
			changes.append(change)
	gear_changes = changes


## Index of the sample at or before [param distance] (never the last one).
func _segment(distance: float) -> int:
	return clampi(distances.bsearch(distance) - 1, 0, distances.size() - 2)


func _share(index: int, distance: float) -> float:
	var span: float = distances[index + 1] - distances[index]
	return clampf((distance - distances[index]) / span, 0.0, 1.0) if span > 0.0 else 0.0
