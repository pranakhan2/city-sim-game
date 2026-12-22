## The road network as ambient cars see it - no nodes, no autoloads, so its
## rules are smoke-tested (tests/test_ambient.gd, tests/test_traffic.gd).
##
## A car's place in the network is a **state**: [code]Vector3i(cell x,
## cell y, heading)[/code] = about to drive into that road cell heading
## that way, in the RIGHT-hand lane. This class answers which states follow
## a state ([method get_next_states]) and finds the way between them
## ([method explore], [method trace]). What a car drives through a cell
## looks like is [DrivePath]'s business; how cars take turns is
## [JunctionBookings]'.
##
## - A car never turns straight back, except at a dead end, where a short
##   car can make a three-point turn (only when it asks for that).
## - Roads that run into the district edge carry on out of town
##   ([method is_border_exit]): a state just outside the grid is a car that
##   has left, one heading in at the edge cell is a car arriving.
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

## Returned by [method trace] users for "no state".
const NO_STATE: Vector3i = Vector3i(-1, -1, -1)

## Grid size in cells.
var size: Vector2i

## Road cell -> CityGrid road neighbour mask (joined road cells only).
var _masks: Dictionary = {}
## Road cell -> mask of every open side: joined roads and ways out of town.
var _open_masks: Dictionary = {}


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
	for cell: Vector2i in road_cells:
		var open: int = _masks[cell]
		for direction: int in DIRECTION_COUNT:
			if is_border_exit(cell, direction):
				open |= 1 << direction
		_open_masks[cell] = open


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


## True if a car can drive out of [param cell] heading [param direction]:
## onto another road or out of town.
func is_open_towards(cell: Vector2i, direction: int) -> bool:
	return int(_open_masks.get(cell, 0)) & (1 << direction) != 0


## True if a car can leave town from [param cell] heading [param direction]:
## the cell is on the district edge, that way is outside, and the road runs
## straight into the edge (it continues on the other side), so roads that
## merely run along the edge don't leak traffic at every cell.
func is_border_exit(cell: Vector2i, direction: int) -> bool:
	if not is_road(cell) or _is_in_bounds(cell + CityGrid.NEIGHBOUR_OFFSETS[direction]):
		return false
	return has_road_towards(cell, reverse(direction))


## Every way out of town: [code]{"cell", "direction"}[/code] (direction =
## heading out).
func get_border_exits() -> Array[Dictionary]:
	var exits: Array[Dictionary] = []
	for cell: Vector2i in _masks:
		for direction: int in DIRECTION_COUNT:
			if is_border_exit(cell, direction):
				exits.append({"cell": cell, "direction": direction})
	return exits


## True if more than two ways meet at [param cell], or it is a dead end
## (where cars turn round across both lanes): one car at a time there.
func is_shared_cell(cell: Vector2i) -> bool:
	return is_road(cell) and _way_count(cell) != 2


## True if there is no way on from [param cell] except back.
func is_dead_end(cell: Vector2i) -> bool:
	return is_road(cell) and _way_count(cell) == 1


## True if [param cell] is a 90-degree bend: a car's nose swings across
## the other lane there.
func is_bend(cell: Vector2i) -> bool:
	return is_road(cell) and _way_count(cell) == 2 and not is_straight(cell)


## True if the road simply runs straight through [param cell].
func is_straight(cell: Vector2i) -> bool:
	var mask: int = int(_open_masks.get(cell, 0))
	return mask == MASK_NORTH_SOUTH or mask == MASK_EAST_WEST


## Ways out of [param cell] for a car that entered heading [param entry]:
## every joined road and way out of town except straight back.
func get_exit_options(cell: Vector2i, entry: int) -> Array[int]:
	var options: Array[int] = []
	for direction: int in DIRECTION_COUNT:
		if direction != reverse(entry) and is_open_towards(cell, direction):
			options.append(direction)
	return options


# --- Finding the way -------------------------------------------------------------------

## The state of a car about to enter [param cell] heading [param heading].
static func state(cell: Vector2i, heading: int) -> Vector3i:
	return Vector3i(cell.x, cell.y, heading)


## Where a car at [param from] can be one cell further on. With
## [param may_turn_round] a dead end leads back the way it came.
func get_next_states(from: Vector3i, may_turn_round: bool) -> Array[Vector3i]:
	var cell: Vector2i = Vector2i(from.x, from.y)
	var next: Array[Vector3i] = []
	if not is_road(cell):
		return next  # Out of town: gone.
	var exits: Array[int] = get_exit_options(cell, from.z)
	if exits.is_empty() and may_turn_round and is_open_towards(cell, reverse(from.z)):
		exits.append(reverse(from.z))
	for direction: int in exits:
		next.append(state(cell + CityGrid.NEIGHBOUR_OFFSETS[direction], direction))
	return next


## Everywhere a car at [param from] can get to: state -> the state before
## it on the shortest way ([constant NO_STATE] for [param from] itself).
## [param within], if not empty, limits it to those states.
func explore(from: Vector3i, may_turn_round: bool, within: Dictionary = {}) -> Dictionary:
	var came_from: Dictionary = {from: NO_STATE}
	var queue: Array[Vector3i] = [from]
	var head: int = 0
	while head < queue.size():
		var at: Vector3i = queue[head]
		head += 1
		for next: Vector3i in get_next_states(at, may_turn_round):
			if came_from.has(next) or (not within.is_empty() and not within.has(next)):
				continue
			came_from[next] = at
			queue.append(next)
	return came_from


## The states from the start of [param came_from] (from [method explore])
## to [param goal], both included; empty if it can't be reached.
static func trace(came_from: Dictionary, goal: Vector3i) -> Array[Vector3i]:
	var way: Array[Vector3i] = []
	if not came_from.has(goal):
		return way
	var at: Vector3i = goal
	while at != NO_STATE:
		way.append(at)
		at = came_from[at]
	way.reverse()
	return way


## States a car can keep driving from for ever without turning round or
## leaving town (state -> true): the loops of the network and the ways
## into them. Buses, which never park, only drive there.
func get_endless_states() -> Dictionary:
	var next_of: Dictionary = {}
	for cell: Vector2i in _masks:
		for heading: int in DIRECTION_COUNT:
			if is_open_towards(cell, reverse(heading)):
				next_of[state(cell, heading)] = get_next_states(state(cell, heading), false)
	# Take away states with nowhere to go on to until none are left.
	var removed_any: bool = true
	while removed_any:
		removed_any = false
		for from: Vector3i in next_of.keys():
			var goes_on: bool = false
			for next: Vector3i in next_of[from]:
				goes_on = goes_on or next_of.has(next)
			if not goes_on:
				next_of.erase(from)
				removed_any = true
	var endless: Dictionary = {}
	for from: Vector3i in next_of:
		endless[from] = true
	return endless


# --- Directions ------------------------------------------------------------------------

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


# --- Internals -------------------------------------------------------------------------

func _is_in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < size.x and cell.y < size.y


## Number of open sides of road [param cell].
func _way_count(cell: Vector2i) -> int:
	var mask: int = int(_open_masks.get(cell, 0))
	var count: int = 0
	for direction: int in DIRECTION_COUNT:
		if mask & (1 << direction):
			count += 1
	return count
