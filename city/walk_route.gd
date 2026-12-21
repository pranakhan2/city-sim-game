## One person's walk along the pavement, from [method Walkways.route_to_point]
## / [method Walkways.route_to_cell], and the kerb manners that go with it -
## no nodes, shared by every kind of walker (household residents, named
## neighbours, ambient townsfolk).
##
## The walk is a polyline of world points; each leg (the stretch arriving
## at a point) may be a zebra crossing. [method advance] moves a walker
## along it:
## - walking up to a crossing (within [code]approach_distance[/code] of
##   its kerb) the walker claims it, so cars stop in time;
## - at the kerb they wait while [method Walkways.is_blocked_for_people]
##   (a car is on it, can no longer stop, or has waited its turn) - at most
##   [code]kerb_wait_max_seconds[/code], then they go anyway (counted in
##   [member Walkways.stats], should almost never happen);
## - on the crossing they claim it every step and never stop.
class_name WalkRoute
extends RefCounted

## World points to walk through (y = 0), in order.
var points: Array[Vector3] = []
## Crossing id of the leg arriving at each point (-1: pavement).
var crossings: Array[int] = []
## Road cell each point relies on (CityGrid.NO_CELL for doors / spots).
var cells: Array[Vector2i] = []
## Index of the point being walked to.
var index: int = 0
## Seconds waited at the current kerb.
var waited: float = 0.0
## True while standing at a kerb waiting to cross.
var waiting: bool = false
## The walk starts out in the carriageway (a map change caught the walker
## mid-crossing): the first leg is finished without waiting.
var starts_on_road: bool = false


## Appends a point (world x, z) whose arriving leg is [param crossing].
func add_point(point: Vector2, crossing: int, cell: Vector2i) -> void:
	var at: Vector3 = Vector3(point.x, 0.0, point.y)
	if not points.is_empty() and points[points.size() - 1].distance_to(at) < 0.005:
		# A zero-length sidestep: keep one point, the crossing flag wins.
		if crossing >= 0:
			crossings[crossings.size() - 1] = crossing
		return
	points.append(at)
	crossings.append(crossing)
	cells.append(cell)


## True if the route has any points (a way was found).
func is_valid() -> bool:
	return points.size() >= 1


## True once the last point is reached.
func is_finished() -> bool:
	return index >= points.size()


## Points still to walk (the one being walked to first).
func remaining_points() -> Array[Vector3]:
	return points.slice(index)


## The point being walked to (or the last one).
func get_target() -> Vector3:
	return points[mini(index, points.size() - 1)]


## Total length from [param from] through the remaining points.
func remaining_length(from: Vector3) -> float:
	var length: float = 0.0
	var previous: Vector3 = from
	for point_index: int in range(index, points.size()):
		length += previous.distance_to(points[point_index])
		previous = points[point_index]
	return length


## True if the walker is on a crossing leg right now.
func is_on_crossing() -> bool:
	return not is_finished() and crossings[index] >= 0 and not waiting and index > 0


## Moves a walker at [param position] up to [param step] world units along
## the route this frame ([param delta] seconds), minding crossings in
## [param walkways] ([param frame] = Engine.get_process_frames()). Returns
## the new position (the same one while waiting at a kerb).
func advance(position: Vector3, step: float, delta: float, walkways: Walkways, frame: int) -> Vector3:
	var at: Vector3 = Vector3(position.x, 0.0, position.z)
	var left: float = step
	while left > 0.0 and not is_finished():
		var crossing: int = crossings[index]
		if crossing >= 0 and walkways != null and index > 0 and not (index == 1 and starts_on_road) and _at_kerb(at):
			walkways.claim_approach(crossing, frame)
			if walkways.is_blocked_for_people(crossing, frame) and waited < walkways.get_value("kerb_wait_max_seconds"):
				waited += delta
				waiting = true
				return at
			if waiting and waited >= walkways.get_value("kerb_wait_max_seconds"):
				Walkways.stats["kerb_timeouts"] = int(Walkways.stats["kerb_timeouts"]) + 1
			waiting = false
		if crossing >= 0 and walkways != null:
			walkways.claim_on(crossing, frame)
		var target: Vector3 = points[index]
		var distance: float = at.distance_to(target)
		if distance <= left:
			at = target
			left -= distance
			index += 1
			waited = 0.0
		else:
			at += (target - at) / distance * left
			left = 0.0
	if walkways != null:
		_claim_ahead(at, walkways, frame)
	return at


## Claims the next crossing while walking up to it (so cars can stop).
func _claim_ahead(at: Vector3, walkways: Walkways, frame: int) -> void:
	var reach: float = walkways.get_value("approach_distance")
	var previous: Vector3 = at
	var travelled: float = 0.0
	for point_index: int in range(index, points.size()):
		if crossings[point_index] >= 0:
			if point_index != index or not is_on_crossing():
				walkways.claim_approach(crossings[point_index], frame)
			return
		travelled += previous.distance_to(points[point_index])
		previous = points[point_index]
		if travelled > reach:
			return


## True if [param at] is the start of the current (crossing) leg: the kerb.
func _at_kerb(at: Vector3) -> bool:
	return at.distance_to(points[index - 1]) < 0.01
