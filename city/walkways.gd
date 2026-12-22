## Where people walk in the city: the pavement network along the roads, the
## zebra crossings, and who has right of way on them - no nodes, no
## autoloads, so the rules are smoke-tested (tests/test_walkways.gd).
##
## Every road cell is a carriageway (cars, two lanes, see [RoadLanes])
## with pavement along every side that is not joined to another road and a
## pavement square in every corner (drawn by [method PlaceholderArt.get_road_mesh];
## the cross-section numbers live there). People walk along
## [constant PlaceholderArt.SIDEWALK_WALK_LINE] on that pavement and only
## step into the carriageway at a **crossing**:
## - every joined arm of a junction (3+ joined roads) has a zebra;
## - a straight road gets a **mid-block** zebra where a building entrance
##   would otherwise be more than [code]crossing_reach_cells[/code] cells
##   (along the road) from a junction, a dead end or another crossing - so
##   nobody walks far to get across, and every stretch with entrances can
##   be crossed (a closed loop without junctions always gets one);
## - dead ends need none: the pavement runs round the end of the road.
## Where a kerbside parking bay is let into the pavement ([ParkingBays],
## [method get_parking_bays]) the walk swings out behind the parked car.
## Roads that run into the district edge are open there (traffic leaves
## town), so they have no pavement across the end.
##
## The pavement graph: four corner nodes per road cell (always on
## pavement: the corner squares), two extra mid-side nodes on a mid-block
## crossing cell; edges run along the pavement strips, between joined
## cells, and across the carriageway only at crossings (with an extra cost
## so people don't zig-zag over the road). [method route_to_point] /
## [method route_to_cell] find a [WalkRoute] from anywhere on or next to the
## pavement (a door, a spot outside a house, part-way along a walk).
## People keep a little to one side: walking with the carriageway on their
## left they step [code]pass_offset[/code] further out, so two people
## passing in opposite directions never walk the same line.
##
## Right of way (runtime state, refreshed every frame by whoever is
## moving; "recent" = this frame or the previous one, so update order does
## not matter): people claim a crossing while walking up to it
## ([method claim_approach]) and while on it ([method claim_on]); cars mark
## crossings they can no longer stop for, or are on
## ([method mark_car_committed]), and may take priority after waiting a
## while ([method assert_car_priority]) so a stream of walkers can't hold a
## car forever. People wait at the kerb while a crossing is
## [method is_blocked_for_people]; cars stop for claimed crossings
## ([CarTraffic]).
class_name Walkways
extends RefCounted

## Number of directions (CityGrid.NEIGHBOUR_OFFSETS order: N, E, S, W).
const DIRECTION_COUNT: int = 4

## Corner signs (x, z) of the four corner nodes: 0 = north-west,
## 1 = north-east, 2 = south-east, 3 = south-west. Side d's corners are
## d and (d + 1) % 4, in clockwise order.
const CORNER_SIGNS: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]

## Crossing kinds: a junction arm (the arm's direction, 0-3) or a
## mid-block crossing on a straight whose traffic runs north-south /
## east-west.
const KIND_MID_NORTH_SOUTH: int = 4
const KIND_MID_EAST_WEST: int = 5

## A crossing claim or car mark counts while it is this many frames old or newer.
const RECENT_FRAMES: int = 1

## Road neighbour masks of straight pieces (the only ones with mid-block crossings).
const MASK_NORTH_SOUTH: int = 5
const MASK_EAST_WEST: int = 10

## Buildings people never walk to (no mid-block crossing needed for them).
const NOT_VISITED_STYLES: Array[String] = ["tree", "road"]

## Share of pass_offset people keep to the right while on a zebra.
const CROSSING_PASS_SHARE: float = 0.25

## Most distance from a point to a pavement node it can step to directly.
const ATTACH_RADIUS: float = 2.6

## Step (world units) for checking that a way does not cut through a bay.
const BAY_CHECK_STEP: float = 0.1

## Fallbacks when data/ambient.json "walkways" lacks a value.
const DEFAULTS: Dictionary = {
	"crossing_reach_cells": 2, "crossing_cost": 1.6, "pass_offset": 0.07,
	"approach_distance": 0.45, "kerb_wait_max_seconds": 6.0, "max_parking_bays": 14,
}

## Counters for tools and benchmarks (shared by every Walkways, never reset
## by a rebuild): walks with a road route but no pavement way
## ("fallback_routes", counted by the walkers: residents then walk the old
## road-centre way, others pick somewhere else), people who
## stopped waiting at a kerb and crossed anyway ("kerb_timeouts").
static var stats: Dictionary = {"fallback_routes": 0, "kerb_timeouts": 0}

## Grid size in cells.
var size: Vector2i

## Tunables (data/ambient.json "walkways").
var settings: Dictionary = {}

## Road cell -> road neighbour mask including open ends at the district edge.
var _masks: Dictionary = {}
## Cells with a mid-block crossing.
var _mid_cells: Dictionary = {}
## Kerbside parking bays, and the pavement they take: road cell ->
## {side of the road: direction towards the bay's middle}.
var _bays: Array[ParkingBays.Bay] = []
var _bay_sides: Dictionary = {}
## Crossing id -> {"cell", "kind", "zone": Rect2 (cell-local x, z), "nodes": [a, b]}.
var _crossings: Array[Dictionary] = []
## Road cell -> crossing ids in it.
var _cell_crossings: Dictionary = {}
## Node id -> road cell it belongs to.
var _node_cells: Dictionary = {}
## Vector3i(cell x, cell y, corner 0-3 / 4 + side for a mid-side node) -> node id.
var _node_ids: Dictionary = {}
## Edge key (see [method _edge_key]) -> {"crossing": int, "outward": Vector2}.
var _edges: Dictionary = {}
var _graph: _WalkGraph

## Right-of-way state: crossing id -> last frame stamped.
var _approach: Dictionary = {}
var _on: Dictionary = {}
var _car_committed: Dictionary = {}
var _car_priority: Dictionary = {}


## Pathfinder over pavement nodes; crossing edges cost extra so people keep
## to their side of the road unless crossing saves a real detour.
class _WalkGraph:
	extends AStar2D
	## Edge key -> cost multiplier (crossings only).
	var multipliers: Dictionary = {}

	func _compute_cost(from_id: int, to_id: int) -> float:
		var cost: float = get_point_position(from_id).distance_to(get_point_position(to_id))
		return cost * float(multipliers.get(Walkways._edge_key(from_id, to_id), 1.0))

	func _estimate_cost(from_id: int, to_id: int) -> float:
		return get_point_position(from_id).distance_to(get_point_position(to_id))


## Builds the network for [param grid]'s roads. [param walk_settings] is
## data/ambient.json "walkways" (see [method settings_from_data]).
func _init(grid: CityGrid, walk_settings: Dictionary = {}) -> void:
	size = grid.size
	settings = walk_settings
	for cell: Vector2i in grid.get_road_cells():
		_masks[cell] = effective_mask(grid, cell)
	_mid_cells = find_mid_block_crossings(grid, int(_value("crossing_reach_cells")))
	_bays = ParkingBays.find(grid, _masks, _mid_cells, int(_value("max_parking_bays")))
	for bay: ParkingBays.Bay in _bays:
		_mark_bay_side(bay.first, bay.side(), bay.heading)
		_mark_bay_side(bay.second, bay.side(), RoadLanes.reverse(bay.heading))
	_build_graph()


## data/ambient.json "walkways" if the game data is loaded, else {}.
## (Lets callers without a settings dictionary - the town batch - agree
## with the city on where the mid-block crossings are.)
static func settings_from_data() -> Dictionary:
	var loop: MainLoop = Engine.get_main_loop()
	if loop is SceneTree and (loop as SceneTree).root.has_node("GameData"):
		var table: Variant = (loop as SceneTree).root.get_node("GameData").call("get_table", "ambient")
		if table is Dictionary:
			return Dictionary(table).get("walkways", {})
	return {}


# --- Layout ----------------------------------------------------------------------------

## [param cell]'s road neighbour mask, plus the side towards the district
## edge when the road runs straight into it (it carries on out of town:
## drawn open, no pavement across it). 0 if it is not a road.
static func effective_mask(grid: CityGrid, cell: Vector2i) -> int:
	if not grid.is_road(cell):
		return 0
	var mask: int = grid.get_road_neighbour_mask(cell)
	for direction: int in DIRECTION_COUNT:
		var outside: Vector2i = cell + CityGrid.NEIGHBOUR_OFFSETS[direction]
		if not grid.is_in_bounds(outside) and mask & (1 << ((direction + 2) % DIRECTION_COUNT)):
			mask |= 1 << direction
	return mask


## Road cells that get a mid-block crossing (cell -> true): see the class
## notes. Deterministic, so the road art and the walkers always agree.
static func find_mid_block_crossings(grid: CityGrid, reach: int) -> Dictionary:
	var masks: Dictionary = {}
	for cell: Vector2i in grid.get_road_cells():
		masks[cell] = effective_mask(grid, cell)
	var entrances: Dictionary = {}
	for building: Dictionary in grid.get_buildings():
		if NOT_VISITED_STYLES.has(String(grid.get_definition(building["id"]).get("style", ""))):
			continue
		var entrance: Vector2i = grid.get_entrance_cell(building)
		if entrance != CityGrid.NO_CELL:
			entrances[entrance] = true
	var chosen: Dictionary = {}
	var visited: Dictionary = {}
	var cells: Array = masks.keys()
	cells.sort()
	for start: Vector2i in cells:
		if visited.has(start) or _bit_count(int(masks[start])) != 2:
			continue
		var chain: Dictionary = _walk_chain(masks, start, visited)
		_cover_chain(chain, masks, entrances, reach, chosen)
	return chosen


## True if [param cell] has a mid-block crossing.
func has_mid_crossing(cell: Vector2i) -> bool:
	return _mid_cells.has(cell)


## Every mid-block crossing cell (cell -> true). Read-only.
func get_mid_block_cells() -> Dictionary:
	return _mid_cells


## Every kerbside parking bay. Read-only.
func get_parking_bays() -> Array[ParkingBays.Bay]:
	return _bays


## Where roads run out of the district: {"cell": Vector2i, "direction": int}.
func get_ways_out() -> Array[Dictionary]:
	var ways: Array[Dictionary] = []
	for cell: Vector2i in _masks:
		for direction: int in DIRECTION_COUNT:
			if int(_masks[cell]) & (1 << direction) and not _masks.has(cell + CityGrid.NEIGHBOUR_OFFSETS[direction]):
				ways.append({"cell": cell, "direction": direction})
	return ways


## [param point] (world, on the pavement) moved back behind the parking bay
## if there is one there, so nobody stands where a car pulls in.
func keep_off_bays(point: Vector3) -> Vector3:
	var cell: Vector2i = point_to_cell(Vector2(point.x, point.z))
	var local: Vector2 = Vector2(point.x, point.z) - cell_centre(cell)
	for side: int in _bay_sides.get(cell, {}):
		var outward: Vector2 = Vector2(CityGrid.NEIGHBOUR_OFFSETS[side])
		var missing: float = ParkingBays.WALK_LINE - local.dot(outward)
		if missing > 0.0 and local.dot(outward) > PlaceholderArt.ROAD_CARRIAGEWAY_HALF_WIDTH:
			return point + Vector3(outward.x, 0.0, outward.y) * missing
	return point


## Road mask used for drawing and walking (see [method effective_mask]).
func get_mask(cell: Vector2i) -> int:
	return int(_masks.get(cell, 0))


## True if [param cell] is a road.
func is_road(cell: Vector2i) -> bool:
	return _masks.has(cell)


## Number of crossings.
func get_crossing_count() -> int:
	return _crossings.size()


## Crossing [param id]: {"cell": Vector2i, "kind": int, "zone": Rect2
## (cell-local x/z: the zebra across the whole carriageway)}. Read-only.
func get_crossing(id: int) -> Dictionary:
	return _crossings[id]


## Ids of the crossings in road [param cell].
func get_cell_crossings(cell: Vector2i) -> Array:
	return _cell_crossings.get(cell, [])


## The zebra area of a crossing of [param kind] (cell-local x, z).
static func crossing_zone(kind: int) -> Rect2:
	var half_width: float = PlaceholderArt.ROAD_CARRIAGEWAY_HALF_WIDTH
	if kind == KIND_MID_NORTH_SOUTH or kind == KIND_MID_EAST_WEST:
		var half_depth: float = PlaceholderArt.CROSSING_MID_DEPTH / 2.0
		if kind == KIND_MID_NORTH_SOUTH:
			return Rect2(-half_width, -half_depth, half_width * 2.0, half_depth * 2.0)
		return Rect2(-half_depth, -half_width, half_depth * 2.0, half_width * 2.0)
	var direction: Vector2 = Vector2(CityGrid.NEIGHBOUR_OFFSETS[kind])
	var centre: Vector2 = direction * PlaceholderArt.SIDEWALK_WALK_LINE
	var extent: Vector2 = Vector2(half_width, PlaceholderArt.CROSSING_DEPTH / 2.0) if direction.x == 0.0 \
		else Vector2(PlaceholderArt.CROSSING_DEPTH / 2.0, half_width)
	return Rect2(centre - extent, extent * 2.0)


## World (x, z) centre of [param cell], the district centred on the origin.
func cell_centre(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2(0.5, 0.5) - Vector2(size) / 2.0) * PlaceholderArt.CELL_SIZE


## The cell containing world point [param point] (x, z).
func point_to_cell(point: Vector2) -> Vector2i:
	var cells: Vector2 = point / PlaceholderArt.CELL_SIZE + Vector2(size) / 2.0
	return Vector2i(floori(cells.x), floori(cells.y))


## True if world point [param point] (x, z) is on a road's carriageway
## (where cars drive). Pavement, buildings and grass are not.
func is_in_carriageway(point: Vector2) -> bool:
	var cell: Vector2i = point_to_cell(point)
	if not _masks.has(cell):
		return false
	for rect: Rect2 in _carriage_rects(cell):
		if rect.has_point(point - cell_centre(cell)):
			return true
	return false


## The crossing whose zebra contains world point [param point], or -1.
func crossing_at(point: Vector2) -> int:
	var cell: Vector2i = point_to_cell(point)
	for id: Variant in get_cell_crossings(cell):
		if (_crossings[int(id)]["zone"] as Rect2).grow(0.02).has_point(point - cell_centre(cell)):
			return int(id)
	return -1


# --- Routes ----------------------------------------------------------------------------

## A walk from [param from] (a world point on or next to the pavement) to
## [param to] (a door, or a spot outside a building, on or next to the
## pavement). [param lateral] (>= 0) moves this walker's line a little
## further out from the road. An invalid (empty) route if there is no way.
func route_to_point(from: Vector3, to: Vector3, lateral: float = 0.0) -> WalkRoute:
	var goal: Vector2 = Vector2(to.x, to.z)
	var goal_nodes: Array[int] = _attach_nodes(goal)
	return _route(Vector2(from.x, from.z), goal, goal_nodes, true, lateral)


## A walk from [param from] to the pavement of road [param cell] (wherever
## on it is nearest along the way: strolls).
func route_to_cell(from: Vector3, cell: Vector2i, lateral: float = 0.0) -> WalkRoute:
	var goal_nodes: Array[int] = []
	for corner: int in DIRECTION_COUNT:
		if _node_ids.has(_corner_key(cell, corner)):
			goal_nodes.append(_node_ids[_corner_key(cell, corner)])
	return _route(Vector2(from.x, from.z), cell_centre(cell), goal_nodes, false, lateral)


## World position (y = 0) of a random corner node of road [param cell],
## for people who start out already on the pavement.
func get_corner_point(cell: Vector2i, corner: int) -> Vector3:
	var point: Vector2 = cell_centre(cell) + _corner_position(cell, corner % DIRECTION_COUNT)
	return Vector3(point.x, 0.0, point.y)


# --- Right of way ----------------------------------------------------------------------

## A person is walking up to crossing [param id] (or waiting at its kerb).
func claim_approach(id: int, frame: int) -> void:
	_approach[id] = frame


## A person is on crossing [param id].
func claim_on(id: int, frame: int) -> void:
	_on[id] = frame


## A car is on crossing [param id] or too close to stop before it.
func mark_car_committed(id: int, frame: int) -> void:
	_car_committed[id] = frame


## A car has waited long enough at crossing [param id]: people not yet on
## it wait until it has gone.
func assert_car_priority(id: int, frame: int) -> void:
	_car_priority[id] = frame


## True while someone is on crossing [param id].
func is_occupied(id: int, frame: int) -> bool:
	return _is_recent(_on, id, frame)


## True while someone is walking up to / waiting at crossing [param id].
func is_approached(id: int, frame: int) -> bool:
	return _is_recent(_approach, id, frame)


## True while people should wait at the kerb of crossing [param id]: a car
## is on it or can no longer stop, or a car has waited its turn.
func is_blocked_for_people(id: int, frame: int) -> bool:
	return _is_recent(_car_committed, id, frame) or _is_recent(_car_priority, id, frame)


## A tunable from data/ambient.json "walkways".
func get_value(key: String) -> float:
	return _value(key)


# --- Internals: chains and mid-block crossings -------------------------------------------

## The run of 2-way cells through [param start] (straights and corners), in
## order, with what lies past each end: {"cells": Array[Vector2i],
## "covered_start": bool, "covered_end": bool, "loop": bool}. An end is
## "covered" (people can get across there) at a junction or a dead end.
static func _walk_chain(masks: Dictionary, start: Vector2i, visited: Dictionary) -> Dictionary:
	visited[start] = true
	var halves: Array = []
	var loop: bool = false
	var ends_covered: Array[bool] = []
	var directions: Array[int] = []
	for direction: int in DIRECTION_COUNT:
		if int(masks[start]) & (1 << direction):
			directions.append(direction)
	for direction: int in directions:
		var half: Array[Vector2i] = []
		var previous: Vector2i = start
		var cell: Vector2i = start + CityGrid.NEIGHBOUR_OFFSETS[direction]
		var covered: bool = false
		while true:
			if cell == start:
				loop = true
				break
			if not masks.has(cell):
				break  # Open end at the district edge: no way across there.
			var degree: int = _bit_count(int(masks[cell]))
			if degree != 2:
				covered = degree != 0
				break
			if visited.has(cell):
				break
			visited[cell] = true
			half.append(cell)
			var next: Vector2i = CityGrid.NO_CELL
			for step: int in DIRECTION_COUNT:
				var candidate: Vector2i = cell + CityGrid.NEIGHBOUR_OFFSETS[step]
				if int(masks[cell]) & (1 << step) and candidate != previous:
					next = candidate
					break
			previous = cell
			cell = next
		halves.append(half)
		ends_covered.append(covered)
	var ordered: Array[Vector2i] = []
	var first: Array = halves[0] if halves.size() > 0 else []
	for index: int in range(first.size() - 1, -1, -1):
		ordered.append(first[index])
	ordered.append(start)
	if halves.size() > 1 and not loop:
		ordered.append_array(halves[1])
	return {"cells": ordered, "covered_start": ends_covered[0] if ends_covered.size() > 0 else false,
		"covered_end": ends_covered[1] if ends_covered.size() > 1 else false, "loop": loop}


## Greedy cover: walking along the chain, every entrance cell must be
## within [param reach] cells of a covered end or a crossing; when one is
## not, a crossing goes right in front of it (or the nearest straight).
static func _cover_chain(chain: Dictionary, masks: Dictionary, entrances: Dictionary, reach: int, chosen: Dictionary) -> void:
	var cells: Array[Vector2i] = chain["cells"]
	var count: int = cells.size()
	var has_entrance: bool = false
	for cell: Vector2i in cells:
		if entrances.has(cell):
			has_entrance = true
	if not has_entrance:
		return
	var last_cover: int = -1 if chain["covered_start"] else -(1 << 20)
	var end_cover: int = count if chain["covered_end"] else (1 << 20)
	if chain["loop"]:
		# A closed loop has no junction to cross at: always one crossing.
		# Start the walk round at it, so it covers both ends.
		for index: int in count:
			if _is_straight(int(masks[cells[index]])):
				var rotated: Array[Vector2i] = cells.slice(index)
				rotated.append_array(cells.slice(0, index))
				cells = rotated
				chosen[cells[0]] = true
				last_cover = 0
				end_cover = count
				break
	for index: int in count:
		if not entrances.has(cells[index]):
			continue
		if index - last_cover <= reach or end_cover - index <= reach:
			continue
		# Right at the entrance if it is a straight, else the nearest
		# straight ahead, else behind, within reach.
		var pick: int = -1
		var candidates: Array[int] = [index]
		for distance: int in range(1, reach + 1):
			candidates.append(index + distance)
		for distance: int in range(1, reach + 1):
			candidates.append(index - distance)
		for candidate: int in candidates:
			if candidate >= 0 and candidate < count and _is_straight(int(masks[cells[candidate]])):
				pick = candidate
				break
		if pick >= 0:
			chosen[cells[pick]] = true
			last_cover = pick


static func _is_straight(mask: int) -> bool:
	return mask == MASK_NORTH_SOUTH or mask == MASK_EAST_WEST


static func _bit_count(mask: int) -> int:
	var count: int = 0
	for direction: int in DIRECTION_COUNT:
		if mask & (1 << direction):
			count += 1
	return count


# --- Internals: graph ------------------------------------------------------------------

func _build_graph() -> void:
	_graph = _WalkGraph.new()
	var cells: Array = _masks.keys()
	cells.sort()
	for cell: Vector2i in cells:
		for corner: int in DIRECTION_COUNT:
			_add_node(_corner_key(cell, corner), cell, _corner_position(cell, corner))
	for cell: Vector2i in cells:
		_link_cell(cell)


func _mark_bay_side(cell: Vector2i, side: int, towards_middle: int) -> void:
	if not _bay_sides.has(cell):
		_bay_sides[cell] = {}
	_bay_sides[cell][side] = towards_middle


## Where people stand at a corner of [param cell] (cell-local): on the walk
## line, or further out where a parking bay takes the pavement.
func _corner_position(cell: Vector2i, corner: int) -> Vector2:
	var signs: Vector2 = CORNER_SIGNS[corner]
	var position: Vector2 = signs * PlaceholderArt.SIDEWALK_WALK_LINE
	var sides: Dictionary = _bay_sides.get(cell, {})
	for side: int in sides:
		var outward: Vector2 = Vector2(CityGrid.NEIGHBOUR_OFFSETS[side])
		var towards_middle: Vector2 = Vector2(CityGrid.NEIGHBOUR_OFFSETS[int(sides[side])])
		if signs.dot(outward) > 0.0 and signs.dot(towards_middle) > 0.0:
			position += outward * (ParkingBays.WALK_LINE - PlaceholderArt.SIDEWALK_WALK_LINE)
	return position


## Edges inside [param cell] (pavement strips, crossings) and to its east
## and south road neighbours (the other two are linked from their side).
func _link_cell(cell: Vector2i) -> void:
	var mask: int = get_mask(cell)
	var junction: bool = _bit_count(mask) >= 3
	var mid_side_nodes: Dictionary = {}
	if _mid_cells.has(cell):
		for side: int in DIRECTION_COUNT:
			if not mask & (1 << side):
				var at: Vector2 = Vector2(CityGrid.NEIGHBOUR_OFFSETS[side]) * PlaceholderArt.SIDEWALK_WALK_LINE
				mid_side_nodes[side] = _add_node(_mid_key(cell, side), cell, at)
	for side: int in DIRECTION_COUNT:
		var a: int = _node_ids[_corner_key(cell, side)]
		var b: int = _node_ids[_corner_key(cell, (side + 1) % DIRECTION_COUNT)]
		var outward: Vector2 = Vector2(CityGrid.NEIGHBOUR_OFFSETS[side])
		if not mask & (1 << side):
			if (_bay_sides.get(cell, {}) as Dictionary).has(side):
				# Round behind the bay, without spreading out: there is just room.
				var behind: int = _add_node(_mid_key(cell, side), cell, outward * ParkingBays.WALK_LINE)
				_add_edge(a, behind, -1, Vector2.ZERO)
				_add_edge(behind, b, -1, Vector2.ZERO)
			elif mid_side_nodes.has(side):
				_add_edge(a, mid_side_nodes[side], -1, outward)
				_add_edge(mid_side_nodes[side], b, -1, outward)
			else:
				_add_edge(a, b, -1, outward)
		elif junction:
			_add_edge(a, b, _add_crossing(cell, side, a, b), Vector2.ZERO)
	if mid_side_nodes.size() == 2:
		var ends: Array = mid_side_nodes.values()
		var kind: int = KIND_MID_NORTH_SOUTH if mask == MASK_NORTH_SOUTH else KIND_MID_EAST_WEST
		_add_edge(int(ends[0]), int(ends[1]), _add_crossing(cell, kind, int(ends[0]), int(ends[1])), Vector2.ZERO)
	for side: int in [1, 2]:
		var neighbour: Vector2i = cell + CityGrid.NEIGHBOUR_OFFSETS[side]
		if not mask & (1 << side) or not _masks.has(neighbour):
			continue
		for corner: int in [side, (side + 1) % DIRECTION_COUNT]:
			var signs: Vector2 = CORNER_SIGNS[corner]
			var across: Vector2 = Vector2(-signs.x, signs.y) if side == 1 else Vector2(signs.x, -signs.y)
			var other: int = _node_ids[_corner_key(neighbour, CORNER_SIGNS.find(across))]
			# Along the pavement past the cell edge: outward is the corner's side.
			var outward: Vector2 = Vector2(0.0, signs.y) if side == 1 else Vector2(signs.x, 0.0)
			if (_bay_sides.get(cell, {}) as Dictionary).get(CityGrid.NEIGHBOUR_OFFSETS.find(Vector2i(outward)), -1) == side:
				outward = Vector2.ZERO  # Behind a parking bay (see above).
			_add_edge(_node_ids[_corner_key(cell, corner)], other, -1, outward)


func _add_node(key: Vector3i, cell: Vector2i, local: Vector2) -> int:
	var id: int = _graph.get_available_point_id()
	_graph.add_point(id, cell_centre(cell) + local)
	_node_ids[key] = id
	_node_cells[id] = cell
	return id


func _add_edge(a: int, b: int, crossing: int, outward: Vector2) -> void:
	_graph.connect_points(a, b)
	_edges[_edge_key(a, b)] = {"crossing": crossing, "outward": outward}
	if crossing >= 0:
		_graph.multipliers[_edge_key(a, b)] = _value("crossing_cost")


func _add_crossing(cell: Vector2i, kind: int, a: int, b: int) -> int:
	var id: int = _crossings.size()
	_crossings.append({"cell": cell, "kind": kind, "zone": crossing_zone(kind), "nodes": [a, b]})
	if not _cell_crossings.has(cell):
		_cell_crossings[cell] = []
	(_cell_crossings[cell] as Array).append(id)
	return id


static func _corner_key(cell: Vector2i, corner: int) -> Vector3i:
	return Vector3i(cell.x, cell.y, corner)


static func _mid_key(cell: Vector2i, side: int) -> Vector3i:
	return Vector3i(cell.x, cell.y, DIRECTION_COUNT + side)


## Key of the undirected edge a-b.
static func _edge_key(a: int, b: int) -> int:
	return mini(a, b) * 1048576 + maxi(a, b)


## Carriageway rectangles of road [param cell] (cell-local): the middle
## square and one per joined arm out to the cell edge.
func _carriage_rects(cell: Vector2i) -> Array[Rect2]:
	var inner: float = PlaceholderArt.ROAD_CARRIAGEWAY_HALF_WIDTH
	var half: float = PlaceholderArt.CELL_SIZE / 2.0
	var rects: Array[Rect2] = [Rect2(-inner, -inner, inner * 2.0, inner * 2.0)]
	var mask: int = get_mask(cell)
	for direction: int in DIRECTION_COUNT:
		if not mask & (1 << direction):
			continue
		match direction:
			0: rects.append(Rect2(-inner, -half, inner * 2.0, half - inner))
			1: rects.append(Rect2(inner, -inner, half - inner, inner * 2.0))
			2: rects.append(Rect2(-inner, inner, inner * 2.0, half - inner))
			3: rects.append(Rect2(-half, -inner, half - inner, inner * 2.0))
	return rects


## True if the segment a-b (world x, z) runs over any carriageway near it.
func _crosses_carriageway(a: Vector2, b: Vector2) -> bool:
	var around: Vector2i = point_to_cell((a + b) / 2.0)
	for dy: int in range(-2, 3):
		for dx: int in range(-2, 3):
			var cell: Vector2i = around + Vector2i(dx, dy)
			if not _masks.has(cell):
				continue
			var centre: Vector2 = cell_centre(cell)
			for rect: Rect2 in _carriage_rects(cell):
				if _segment_hits_rect(a - centre, b - centre, rect.grow(-0.01)):
					return true
	return false


## Pavement nodes a walker at [param point] can step to without crossing a
## carriageway (nearest first is not needed: A* weighs the distance).
func _attach_nodes(point: Vector2) -> Array[int]:
	var nodes: Array[int] = []
	var around: Vector2i = point_to_cell(point)
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			var cell: Vector2i = around + Vector2i(dx, dy)
			if not _masks.has(cell):
				continue
			for key: Vector3i in _cell_node_keys(cell):
				var id: int = _node_ids[key]
				var at: Vector2 = _graph.get_point_position(id)
				if at.distance_to(point) <= ATTACH_RADIUS and not _crosses_carriageway(point, at) and not _crosses_bay(point, at):
					nodes.append(id)
	return nodes


## True if the straight line from [param from] to [param to] cuts through a
## parking bay (standing in one already doesn't count).
func _crosses_bay(from: Vector2, to: Vector2) -> bool:
	if _is_in_bay(from):
		return false
	var steps: int = ceili(from.distance_to(to) / BAY_CHECK_STEP)
	for step: int in range(1, steps):
		if _is_in_bay(from.lerp(to, float(step) / steps)):
			return true
	return false


func _is_in_bay(point: Vector2) -> bool:
	for bay: ParkingBays.Bay in _bays:
		var offset: Vector2 = point - (cell_centre(bay.first) + cell_centre(bay.second)) / 2.0
		var out: float = offset.dot(RoadLanes.right_of(bay.heading))
		if out > PlaceholderArt.ROAD_CARRIAGEWAY_HALF_WIDTH and out < ParkingBays.WALK_LINE - BAY_CHECK_STEP \
				and absf(offset.dot(RoadLanes.direction_vector(bay.heading))) < PlaceholderArt.CELL_SIZE / 2.0:
			return true
	return false


func _cell_node_keys(cell: Vector2i) -> Array[Vector3i]:
	var keys: Array[Vector3i] = []
	for corner: int in DIRECTION_COUNT:
		keys.append(_corner_key(cell, corner))
	for side: int in DIRECTION_COUNT:
		var key: Vector3i = _mid_key(cell, side)
		if _node_ids.has(key):
			keys.append(key)
	return keys


## A walker standing in the carriageway (a map change caught them
## mid-crossing): they finish crossing to the nearer kerb of that crossing.
func _escape_nodes(point: Vector2) -> Dictionary:
	var crossing: int = crossing_at(point)
	if crossing >= 0:
		return {"nodes": (_crossings[crossing]["nodes"] as Array).duplicate(), "crossing": crossing}
	var cell: Vector2i = point_to_cell(point)
	var nodes: Array = []
	if _masks.has(cell):
		for key: Vector3i in _cell_node_keys(cell):
			nodes.append(_node_ids[key])
	return {"nodes": nodes, "crossing": -1}


func _route(from: Vector2, goal: Vector2, goal_nodes: Array[int], keep_goal: bool, lateral: float) -> WalkRoute:
	var route: WalkRoute = WalkRoute.new()
	var start_nodes: Array = _attach_nodes(from)
	var start_crossing: int = -1
	if start_nodes.is_empty() and is_in_carriageway(from):
		var escape: Dictionary = _escape_nodes(from)
		start_nodes = escape["nodes"]
		start_crossing = int(escape["crossing"])
	if start_nodes.is_empty() or goal_nodes.is_empty():
		return route
	var start_id: int = _graph.get_available_point_id()
	_graph.add_point(start_id, from)
	for id: Variant in start_nodes:
		_graph.connect_points(start_id, int(id), false)
	var goal_id: int = _graph.get_available_point_id()
	_graph.add_point(goal_id, goal)
	for id: int in goal_nodes:
		_graph.connect_points(id, goal_id, false)
	var path: PackedInt64Array = _graph.get_id_path(start_id, goal_id)
	_graph.remove_point(start_id)
	_graph.remove_point(goal_id)
	if path.size() < 2:
		return route
	var positions: Array[Vector2] = [from]
	var flags: Array[int] = [start_crossing]
	var offsets: Array[Vector2] = [Vector2.ZERO]
	var cells: Array[Vector2i] = [CityGrid.NO_CELL]
	var pass_offset: float = _value("pass_offset")
	for index: int in range(1, path.size()):
		var id: int = int(path[index])
		var is_goal: bool = index == path.size() - 1
		var previous: int = int(path[index - 1])
		var at: Vector2 = goal if is_goal else _graph.get_point_position(id)
		var edge: Dictionary = _edges.get(_edge_key(previous, id), {})
		var heading: Vector2 = (at - positions[index - 1]).normalized()
		var right: Vector2 = Vector2(-heading.y, heading.x)
		var offset: Vector2 = Vector2.ZERO
		if not edge.is_empty() and int(edge["crossing"]) >= 0:
			# Keep right on the zebra too, but stay near its middle line.
			offset = right * pass_offset * CROSSING_PASS_SHARE
		elif not edge.is_empty():
			var outward: Vector2 = edge["outward"]
			offset = outward * (lateral + (pass_offset if right.dot(outward) > 0.0 else 0.0))
		positions.append(at)
		flags.append(int(edge.get("crossing", -1)) if index > 1 else (start_crossing if start_crossing >= 0 else -1))
		offsets.append(offset)
		cells.append(CityGrid.NO_CELL if is_goal else _node_cells[id])
	if not keep_goal:
		positions.pop_back()
		flags.pop_back()
		offsets.pop_back()
		cells.pop_back()
	_fill_route(route, positions, flags, offsets, cells)
	route.starts_on_road = start_crossing >= 0 or is_in_carriageway(from)
	return route


## Turns graph points with per-edge offsets into the walked polyline: a
## corner between two offset strips is shifted by both; where the offset
## changes otherwise (onto a crossing, off it) there is a small sidestep
## on the pavement, so the kerb point is where people wait.
func _fill_route(route: WalkRoute, positions: Array[Vector2], flags: Array[int], offsets: Array[Vector2], cells: Array[Vector2i]) -> void:
	var count: int = positions.size()
	route.add_point(positions[0], -1, CityGrid.NO_CELL)
	for index: int in range(1, count):
		# offsets[i] is the offset of the edge arriving at point i.
		var arriving: Vector2 = offsets[index]
		var leaving: Vector2 = offsets[index + 1] if index + 1 < count else Vector2.ZERO
		var point: Vector2 = positions[index]
		if index == count - 1 and cells[index] == CityGrid.NO_CELL:
			route.add_point(point, flags[index], cells[index])  # The goal itself: no offset.
		elif arriving.is_equal_approx(leaving):
			route.add_point(point + arriving, flags[index], cells[index])
		elif arriving != Vector2.ZERO and leaving != Vector2.ZERO and absf(arriving.normalized().dot(leaving.normalized())) < 0.1:
			route.add_point(point + arriving + leaving, flags[index], cells[index])
		else:
			route.add_point(point + arriving, flags[index], cells[index])
			route.add_point(point + leaving, -1, cells[index])


## Liang-Barsky: does segment a-b pass through [param rect]?
static func _segment_hits_rect(a: Vector2, b: Vector2, rect: Rect2) -> bool:
	var delta: Vector2 = b - a
	var t_min: float = 0.0
	var t_max: float = 1.0
	var p: Array[float] = [-delta.x, delta.x, -delta.y, delta.y]
	var q: Array[float] = [a.x - rect.position.x, rect.end.x - a.x, a.y - rect.position.y, rect.end.y - a.y]
	for index: int in 4:
		if is_zero_approx(p[index]):
			if q[index] < 0.0:
				return false
			continue
		var t: float = q[index] / p[index]
		if p[index] < 0.0:
			t_min = maxf(t_min, t)
		else:
			t_max = minf(t_max, t)
		if t_min > t_max:
			return false
	return true


func _is_recent(stamps: Dictionary, id: int, frame: int) -> bool:
	return stamps.has(id) and int(stamps[id]) >= frame - RECENT_FRAMES


func _value(key: String) -> float:
	return float(settings.get(key, DEFAULTS[key]))
