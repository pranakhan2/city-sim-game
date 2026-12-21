## The road network as ambient traffic sees it - no nodes, no autoloads,
## so its rules are smoke-tested (tests/test_ambient.gd).
##
## - Which way a car may leave a road cell, given the way it came in
##   ([method get_exit_options], [method choose_exit]): never straight back
##   unless it is a dead end (then it U-turns); roads that run into the
##   district edge count as leading out of town ([method is_border_exit]).
## - The lane a car follows through one cell ([method lane_path]):
##   **traffic keeps to the RIGHT** - a car drives [code]lane_offset[/code]
##   to the right of the road's centre line, turns right on a tight curve
##   and left on a wide one, and U-turns in a loop. Paths are small
##   polylines in cell-local coordinates (cell centre = origin), cached per
##   (entry, exit) pair, so cars only interpolate at runtime.
## - Where a car pulling into / out of a building or the end of a dead end
##   stops / starts: at the kerb ([method kerb_lane_path]), never over the
##   pavement. (People walk on the pavement: see [Walkways].)
##
## Directions are indices into [constant CityGrid.NEIGHBOUR_OFFSETS]:
## 0 = north (-z), 1 = east (+x), 2 = south (+z), 3 = west (-x), matching
## the CityGrid.ROAD_* bits.
class_name RoadLanes
extends RefCounted

## How a car passes through a cell.
enum Turn { STRAIGHT, RIGHT, LEFT, U_TURN }

## Number of directions.
const DIRECTION_COUNT: int = 4
## Connection masks of the two straight road pieces (N+S, E+W).
const MASK_NORTH_SOUTH: int = CityGrid.ROAD_NORTH | CityGrid.ROAD_SOUTH
const MASK_EAST_WEST: int = CityGrid.ROAD_EAST | CityGrid.ROAD_WEST

## Half a cell in world units (cell-local coordinates run -HALF..HALF).
const HALF_CELL: float = PlaceholderArt.CELL_SIZE / 2.0

## Points sampled along a turn / U-turn curve.
const TURN_SAMPLES: int = 16
const U_TURN_SAMPLES: int = 12

## How far into the cell a U-turn loop reaches (share of half a cell).
const U_TURN_REACH: float = 0.55

## Straight on is this many times likelier than each turn.
const STRAIGHT_WEIGHT: float = 2.0

## Grid size in cells.
var size: Vector2i

## Road cell -> CityGrid road neighbour mask.
var _masks: Dictionary = {}

## Cache of lane polylines: "entry_exit_offset" -> PackedVector3Array.
static var _path_cache: Dictionary = {}


## Builds the network from [param road_cells] in a grid of [param grid_size].
func _init(grid_size: Vector2i, road_cells: Array[Vector2i]) -> void:
	size = grid_size
	for cell: Vector2i in road_cells:
		_masks[cell] = 0
	for cell: Vector2i in road_cells:
		var mask: int = 0
		for direction: int in DIRECTION_COUNT:
			if _masks.has(cell + CityGrid.NEIGHBOUR_OFFSETS[direction]):
				mask |= 1 << direction
		_masks[cell] = mask


## The network of [param grid]'s current roads.
static func from_grid(grid: CityGrid) -> RoadLanes:
	return RoadLanes.new(grid.size, grid.get_road_cells())


## True if [param cell] is a road.
func is_road(cell: Vector2i) -> bool:
	return _masks.has(cell)


## Number of road cells.
func get_cell_count() -> int:
	return _masks.size()


## Every road cell.
func get_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for cell: Vector2i in _masks:
		cells.append(cell)
	return cells


## Road neighbour mask of [param cell] (0 if not a road).
func get_mask(cell: Vector2i) -> int:
	return int(_masks.get(cell, 0))


## True if [param direction] leads from road [param cell] to another road.
func has_road_towards(cell: Vector2i, direction: int) -> bool:
	return get_mask(cell) & (1 << direction) != 0


## True if a car can leave town from [param cell] heading [param direction]:
## the cell is on the district edge, that way is outside, and the road runs
## straight into the edge (it continues on the other side), so roads that
## merely run along the edge don't leak traffic at every cell.
func is_border_exit(cell: Vector2i, direction: int) -> bool:
	if not is_road(cell):
		return false
	var outside: Vector2i = cell + CityGrid.NEIGHBOUR_OFFSETS[direction]
	if _is_in_bounds(outside):
		return false
	return has_road_towards(cell, reverse(direction))


## Road cells where a car can enter town from outside, as
## [code]{"cell", "direction"}[/code] (direction = heading into town).
func get_border_entries() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for cell: Vector2i in _masks:
		for direction: int in DIRECTION_COUNT:
			if is_border_exit(cell, direction):
				entries.append({"cell": cell, "direction": reverse(direction)})
	return entries


## True if more than two roads meet at [param cell], or it is a dead end
## (where cars pull in across both lanes): only one car at a time there.
func is_shared_cell(cell: Vector2i) -> bool:
	var connections: int = _bit_count(get_mask(cell))
	return connections >= 3 or connections <= 1


## True if [param cell] is a 90-degree bend (two roads, not opposite):
## a long vehicle's body swings across the other lane there.
func is_bend(cell: Vector2i) -> bool:
	var mask: int = get_mask(cell)
	return _bit_count(mask) == 2 and mask != MASK_NORTH_SOUTH and mask != MASK_EAST_WEST


## Ways out of [param cell] for a car that entered heading [param entry]:
## every joined road and border exit except straight back.
func get_exit_options(cell: Vector2i, entry: int) -> Array[int]:
	var options: Array[int] = []
	for direction: int in DIRECTION_COUNT:
		if direction == reverse(entry):
			continue
		if has_road_towards(cell, direction) or is_border_exit(cell, direction):
			options.append(direction)
	return options


## Picks how to leave [param cell] after entering heading [param entry]:
## one of [param preferred] if any is possible (e.g. a way out of town
## when the trip is over), else a random option with straight on favoured
## - skipping [param avoided] ones (e.g. leaving town too early) unless
## nothing else is left - else back the way it came (a dead end: U-turn).
## [param roll] is a random number in [0, 1).
func choose_exit(cell: Vector2i, entry: int, roll: float, preferred: Array[int] = [], avoided: Array[int] = []) -> int:
	var options: Array[int] = get_exit_options(cell, entry)
	if options.is_empty():
		return reverse(entry)
	var allowed: Array[int] = []
	for direction: int in options:
		if not avoided.has(direction):
			allowed.append(direction)
	if not allowed.is_empty():
		options = allowed
	var wanted: Array[int] = []
	for direction: int in preferred:
		if options.has(direction):
			wanted.append(direction)
	if not wanted.is_empty():
		return wanted[mini(int(roll * wanted.size()), wanted.size() - 1)]
	var total: float = 0.0
	for direction: int in options:
		total += _exit_weight(entry, direction)
	var pick: float = roll * total
	for direction: int in options:
		pick -= _exit_weight(entry, direction)
		if pick < 0.0:
			return direction
	return options[options.size() - 1]


# --- Geometry ------------------------------------------------------------------------

## The opposite direction.
static func reverse(direction: int) -> int:
	return (direction + 2) % DIRECTION_COUNT


## How a car entering heading [param entry] and leaving heading [param exit] turns.
static func turn_kind(entry: int, exit: int) -> Turn:
	if exit == entry:
		return Turn.STRAIGHT
	if exit == (entry + 1) % DIRECTION_COUNT:
		return Turn.RIGHT
	if exit == reverse(entry):
		return Turn.U_TURN
	return Turn.LEFT


## World-space (x, z) unit vector of [param direction].
static func direction_vector(direction: int) -> Vector2:
	return Vector2(CityGrid.NEIGHBOUR_OFFSETS[direction])


## The right-hand side of travelling along [param direction] (x, z),
## seen from above with north = -z: heading north, right is east.
static func right_of(direction: int) -> Vector2:
	var forward: Vector2 = direction_vector(direction)
	return Vector2(-forward.y, forward.x)


## The polyline (cell-local, y = 0) a car follows through a cell, entering
## heading [param entry] and leaving heading [param exit], keeping
## [param lane_offset] to the right of the centre line. Shared - don't modify.
static func lane_path(entry: int, exit: int, lane_offset: float) -> PackedVector3Array:
	var key: String = "%d_%d_%.3f" % [entry, exit, lane_offset]
	if _path_cache.has(key):
		return _path_cache[key]
	var start: Vector2 = -direction_vector(entry) * HALF_CELL + right_of(entry) * lane_offset
	var end: Vector2 = direction_vector(exit) * HALF_CELL + right_of(exit) * lane_offset
	var points: PackedVector3Array = []
	match turn_kind(entry, exit):
		Turn.STRAIGHT:
			points = _to_3d([start, end])
		Turn.U_TURN:
			var reach: Vector2 = direction_vector(entry) * HALF_CELL * U_TURN_REACH
			points = _sample_cubic(start, reach + right_of(entry) * lane_offset * 1.2, reach + right_of(exit) * lane_offset * 1.2, end, U_TURN_SAMPLES)
		_:
			# Where the two lane lines cross: the natural corner of the curve.
			var corner: Vector2 = right_of(entry) * lane_offset + right_of(exit) * lane_offset
			points = _sample_quadratic(start, corner, end, TURN_SAMPLES)
	_path_cache[key] = points
	return points


## Total length of a polyline.
static func polyline_length(points: PackedVector3Array) -> float:
	var length: float = 0.0
	for index: int in range(1, points.size()):
		length += points[index - 1].distance_to(points[index])
	return length


## [method lane_path] cut off at the kerb: a car pulling into a building
## or the closed end of a dead end stops at the edge of the carriageway
## (it shrinks away there) instead of driving over the pavement, and one
## pulling out starts there. [param trim_start] cuts the start (entry side),
## [param trim_end] the end (exit side), at [param kerb] from the centre.
static func kerb_lane_path(entry: int, exit: int, lane_offset: float, trim_start: bool, trim_end: bool, kerb: float) -> PackedVector3Array:
	var key: String = "%d_%d_%.3f_%s_%s_%.3f" % [entry, exit, lane_offset, trim_start, trim_end, kerb]
	if _path_cache.has(key):
		return _path_cache[key]
	var points: PackedVector3Array = lane_path(entry, exit, lane_offset)
	if trim_end:
		points = _clip_beyond(points, direction_vector(exit), kerb)
	if trim_start:
		points.reverse()
		points = _clip_beyond(points, -direction_vector(entry), kerb)
		points.reverse()
	_path_cache[key] = points
	return points


# --- Internals -------------------------------------------------------------------------

func _is_in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < size.x and cell.y < size.y


static func _exit_weight(entry: int, exit: int) -> float:
	return STRAIGHT_WEIGHT if exit == entry else 1.0


static func _bit_count(mask: int) -> int:
	var count: int = 0
	for direction: int in DIRECTION_COUNT:
		if mask & (1 << direction):
			count += 1
	return count


## Direction from cells[index] to cells[index + 1], or -1 if not neighbours.
static func _step_direction(cells: Array[Vector2i], index: int) -> int:
	if index < 0 or index + 1 >= cells.size():
		return -1
	return CityGrid.NEIGHBOUR_OFFSETS.find(cells[index + 1] - cells[index])


## [param points] up to where they first go further than [param limit]
## along [param direction] (cut exactly at the limit).
static func _clip_beyond(points: PackedVector3Array, direction: Vector2, limit: float) -> PackedVector3Array:
	var clipped: PackedVector3Array = []
	var axis: Vector3 = Vector3(direction.x, 0.0, direction.y)
	for index: int in points.size():
		var reach: float = points[index].dot(axis)
		if reach <= limit:
			clipped.append(points[index])
			continue
		if index > 0:
			var before: float = points[index - 1].dot(axis)
			var t: float = clampf((limit - before) / (reach - before), 0.0, 1.0)
			clipped.append(points[index - 1].lerp(points[index], t))
		break
	if clipped.size() < 2:
		# Starts beyond the limit already: keep a tiny stub so it is drivable.
		return points.slice(0, 2)
	return clipped


static func _to_3d(points: Array[Vector2]) -> PackedVector3Array:
	var result: PackedVector3Array = []
	for point: Vector2 in points:
		result.append(Vector3(point.x, 0.0, point.y))
	return result


static func _sample_quadratic(a: Vector2, control: Vector2, b: Vector2, samples: int) -> PackedVector3Array:
	var points: Array[Vector2] = []
	for step: int in samples + 1:
		var t: float = float(step) / samples
		points.append(a.lerp(control, t).lerp(control.lerp(b, t), t))
	return _to_3d(points)


static func _sample_cubic(a: Vector2, c1: Vector2, c2: Vector2, b: Vector2, samples: int) -> PackedVector3Array:
	var points: Array[Vector2] = []
	for step: int in samples + 1:
		points.append(a.bezier_interpolate(c1, c2, b, float(step) / samples))
	return _to_3d(points)
