## Pure city grid model and placement rules - no nodes, no autoloads.
##
## Knows which cells each building covers, where the roads are, whether a
## building may go somewhere, which road cell is a building's entrance, and
## how to walk from one road cell to another. [CityMap] wraps it with the
## game rules that need autoloads (cost, unlock level, saving), and the city
## view draws from it. Because it is a plain object it can be smoke-tested
## headlessly (tests/test_city_grid.gd).
##
## Coordinates: cells run from (0, 0) to (size.x - 1, size.y - 1); x grows
## to the east (+x in the world), y grows to the south (+z in the world).
## A building record is [code]{"id": String, "cell": Vector2i, "rotation": int}[/code]
## (the same shape GameState saves) where "cell" is the origin: the
## top-left (smallest x and y) cell of the rotated footprint.
##
## Rotation is the number of 90-degree turns (0-3). A footprint of [w, d]
## is d deep with the front (door) on the +y side; each turn swaps w and d
## and turns the front, in order: south, east, north, west.
class_name CityGrid
extends RefCounted

## Result of [method check_placement]: whether it is allowed and, if not,
## a short player-facing reason.
class PlacementCheck:
	extends RefCounted
	## True when the building may be placed.
	var ok: bool = true
	## Player-facing explanation when [member ok] is false ("" when ok).
	var reason: String = ""

	func _init(is_ok: bool = true, why: String = "") -> void:
		ok = is_ok
		reason = why

	## A failed check with [param why] as the reason.
	static func refuse(why: String) -> PlacementCheck:
		return PlacementCheck.new(false, why)


## Returned instead of a cell when there is none (e.g. no entrance).
const NO_CELL: Vector2i = Vector2i(-1, -1)

## Number of distinct rotations (quarter turns).
const ROTATION_COUNT: int = 4

## Bits of [method get_road_neighbour_mask]: which neighbours are roads.
const ROAD_NORTH: int = 1
const ROAD_EAST: int = 2
const ROAD_SOUTH: int = 4
const ROAD_WEST: int = 8

## Neighbour offsets in the same order as the ROAD_* bits.
const NEIGHBOUR_OFFSETS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]

## Direction the front (door) faces for each rotation, as a grid offset.
## Rotation 0 faces south (+y); rotating the mesh +90 degrees about the
## vertical axis turns world +z towards +x, i.e. south -> east.
const FRONT_DIRECTIONS: Array[Vector2i] = [Vector2i(0, 1), Vector2i(1, 0), Vector2i(0, -1), Vector2i(-1, 0)]

## Building category that forms the road network.
const ROAD_CATEGORY: String = "road"

## Player-facing placement refusal reasons.
const REASON_UNKNOWN: String = "Unknown building"
const REASON_OUT_OF_BOUNDS: String = "Outside the district"
const REASON_OCCUPIED: String = "Something is already here"

## Grid size in cells.
var size: Vector2i

## Building id -> definition (as in data/buildings.json). Read-only.
var _definitions: Dictionary = {}

## Origin cell -> building record.
var _buildings_by_origin: Dictionary = {}

## Every covered cell -> origin cell of the building covering it.
var _occupancy: Dictionary = {}

## Road cells (value unused).
var _roads: Dictionary = {}

## Pathfinder over road cells only (everything else is solid).
var _astar: AStarGrid2D

## Building id -> "serves" dictionary that replaces the definition's (the
## family house's comes from its furniture, see [method set_serves_override]).
var _serves_overrides: Dictionary = {}


## Creates an empty grid of [param grid_size] cells. [param definitions]
## maps building id -> definition dictionary (footprint, category, serves...).
func _init(grid_size: Vector2i, definitions: Dictionary) -> void:
	size = grid_size
	_definitions = definitions
	_astar = AStarGrid2D.new()
	_astar.region = Rect2i(Vector2i.ZERO, size)
	_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	_astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	_astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	_astar.update()
	_astar.fill_solid_region(_astar.region, true)


# --- Definitions and footprints ---------------------------------------------

## The definition for [param building_id], or {} if unknown.
func get_definition(building_id: String) -> Dictionary:
	return _definitions.get(building_id, {})


## True if [param building_id] is a road piece.
func is_road_building(building_id: String) -> bool:
	return String(get_definition(building_id).get("category", "")) == ROAD_CATEGORY


## Width/depth in cells of [param building_id] after [param rotation] turns.
func get_footprint_size(building_id: String, rotation: int) -> Vector2i:
	var footprint: Array = get_definition(building_id).get("footprint", [1, 1])
	var cells: Vector2i = Vector2i(int(footprint[0]), int(footprint[1]))
	return Vector2i(cells.y, cells.x) if normalize_rotation(rotation) % 2 == 1 else cells


## Every cell a building would cover with its origin at [param origin].
func get_footprint_cells(building_id: String, origin: Vector2i, rotation: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var footprint: Vector2i = get_footprint_size(building_id, rotation)
	for y: int in footprint.y:
		for x: int in footprint.x:
			cells.append(origin + Vector2i(x, y))
	return cells


## [param rotation] wrapped into 0..3.
static func normalize_rotation(rotation: int) -> int:
	return posmod(rotation, ROTATION_COUNT)


## Grid direction the front of a building faces at [param rotation].
static func get_front_direction(rotation: int) -> Vector2i:
	return FRONT_DIRECTIONS[normalize_rotation(rotation)]


## What [param building_id] restores per standard visit (need -> points):
## its override if one is set, else the definition's "serves".
func get_serves(building_id: String) -> Dictionary:
	if _serves_overrides.has(building_id):
		return _serves_overrides[building_id]
	return get_definition(building_id).get("serves", {})


## Replaces what every [param building_id] building serves (e.g. the family
## house, whose restore amounts depend on its furniture). An empty
## dictionary means it serves nothing; [method clear_serves_override]
## goes back to the definition.
func set_serves_override(building_id: String, serves: Dictionary) -> void:
	_serves_overrides[building_id] = serves.duplicate()


## Removes an override set with [method set_serves_override].
func clear_serves_override(building_id: String) -> void:
	_serves_overrides.erase(building_id)


# --- Cells ---------------------------------------------------------------------

## True if [param cell] lies inside the grid.
func is_in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < size.x and cell.y < size.y


## True if [param cell] is inside the grid and nothing covers it.
func is_cell_free(cell: Vector2i) -> bool:
	return is_in_bounds(cell) and not _occupancy.has(cell)


## True if a road piece covers [param cell].
func is_road(cell: Vector2i) -> bool:
	return _roads.has(cell)


## Every road cell.
func get_road_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for cell: Vector2i in _roads:
		cells.append(cell)
	return cells


## Bit mask (ROAD_NORTH | ROAD_EAST | ...) of which neighbours of
## [param cell] are roads. Used to draw straight pieces vs junctions.
func get_road_neighbour_mask(cell: Vector2i) -> int:
	var mask: int = 0
	for index: int in NEIGHBOUR_OFFSETS.size():
		if is_road(cell + NEIGHBOUR_OFFSETS[index]):
			mask |= 1 << index
	return mask


# --- Placement -----------------------------------------------------------------

## Whether [param building_id] fits with its origin at [param origin].
## Checks only the grid (known id, bounds, overlap); cost and unlock level
## are CityMap's job. A building whose origin is [param ignore_origin] is
## treated as absent, so a building being moved may overlap its old spot.
func check_placement(building_id: String, origin: Vector2i, rotation: int, ignore_origin: Vector2i = NO_CELL) -> PlacementCheck:
	if get_definition(building_id).is_empty():
		return PlacementCheck.refuse(REASON_UNKNOWN)
	for cell: Vector2i in get_footprint_cells(building_id, origin, rotation):
		if not is_in_bounds(cell):
			return PlacementCheck.refuse(REASON_OUT_OF_BOUNDS)
		if _occupancy.has(cell) and _occupancy[cell] != ignore_origin:
			return PlacementCheck.refuse(REASON_OCCUPIED)
	return PlacementCheck.new()


## Adds a building without checking (call [method check_placement] first).
## Returns the stored record.
func add_building(building_id: String, origin: Vector2i, rotation: int = 0) -> Dictionary:
	var record: Dictionary = {"id": building_id, "cell": origin, "rotation": normalize_rotation(rotation)}
	_buildings_by_origin[origin] = record
	for cell: Vector2i in get_footprint_cells(building_id, origin, rotation):
		_occupancy[cell] = origin
		if is_road_building(building_id):
			_roads[cell] = true
			_astar.set_point_solid(cell, false)
	return record


## Removes the building whose origin is [param origin]. Returns its record,
## or {} if there was none.
func remove_building(origin: Vector2i) -> Dictionary:
	var record: Dictionary = _buildings_by_origin.get(origin, {})
	if record.is_empty():
		return {}
	_buildings_by_origin.erase(origin)
	for cell: Vector2i in get_footprint_cells(record["id"], origin, record["rotation"]):
		_occupancy.erase(cell)
		if _roads.erase(cell):
			_astar.set_point_solid(cell, true)
	return record


## Removes everything.
func clear() -> void:
	for origin: Vector2i in _buildings_by_origin.keys():
		remove_building(origin)


# --- Queries -------------------------------------------------------------------

## Every building record (roads included), in no particular order.
func get_buildings() -> Array[Dictionary]:
	var records: Array[Dictionary] = []
	for record: Dictionary in _buildings_by_origin.values():
		records.append(record)
	return records


## The building covering [param cell] (any cell of its footprint), or {}.
func get_building_at(cell: Vector2i) -> Dictionary:
	if not _occupancy.has(cell):
		return {}
	return _buildings_by_origin.get(_occupancy[cell], {})


## Cells of [param building] (a record).
func get_building_cells(building: Dictionary) -> Array[Vector2i]:
	return get_footprint_cells(building["id"], building["cell"], building["rotation"])


## In-bounds cells touching [param building]'s footprint edge (no corners).
func get_adjacent_cells(building: Dictionary) -> Array[Vector2i]:
	var covered: Array[Vector2i] = get_building_cells(building)
	var adjacent: Array[Vector2i] = []
	for cell: Vector2i in covered:
		for offset: Vector2i in NEIGHBOUR_OFFSETS:
			var neighbour: Vector2i = cell + offset
			if is_in_bounds(neighbour) and not covered.has(neighbour) and not adjacent.has(neighbour):
				adjacent.append(neighbour)
	return adjacent


## True if any cell next to [param building] is a road. Roads themselves
## and buildings that do not need a road count as connected.
func is_connected_to_road(building: Dictionary) -> bool:
	if not needs_road(building):
		return true
	return get_entrance_cell(building) != NO_CELL


## True if [param building]'s definition says it only works next to a road.
func needs_road(building: Dictionary) -> bool:
	return bool(get_definition(building["id"]).get("requires_road", false))


## The road cell a visitor uses to enter [param building], or [constant NO_CELL].
## Prefers road cells in front of the door (closest to the door first), then
## any other adjacent road, so a building is never "unreachable" just
## because it was rotated the wrong way.
func get_entrance_cell(building: Dictionary) -> Vector2i:
	var door: Vector2 = get_door_position(building)
	var best: Vector2i = NO_CELL
	var best_score: float = INF
	var front: Vector2i = get_front_direction(building["rotation"])
	for cell: Vector2i in get_adjacent_cells(building):
		if not is_road(cell):
			continue
		var score: float = (Vector2(cell) + Vector2(0.5, 0.5)).distance_to(door)
		var is_in_front: bool = _is_on_front_side(building, cell, front)
		if not is_in_front:
			# Any front cell beats any side cell.
			score += float(size.x + size.y)
		if score < best_score:
			best_score = score
			best = cell
	return best


## The door's position in grid units (cell corners are whole numbers): the
## middle of the footprint's front edge.
func get_door_position(building: Dictionary) -> Vector2:
	var footprint: Vector2 = Vector2(get_footprint_size(building["id"], building["rotation"]))
	var centre: Vector2 = Vector2(building["cell"]) + footprint / 2.0
	var front: Vector2 = Vector2(get_front_direction(building["rotation"]))
	return centre + front * footprint / 2.0


## Buildings whose definition serves [param need] (e.g. "hunger"), best
## first (largest amount restored). With [param only_connected] (default)
## buildings that need a road but have none are left out.
func get_buildings_serving(need: String, only_connected: bool = true) -> Array[Dictionary]:
	var serving: Array[Dictionary] = []
	for record: Dictionary in get_buildings():
		var serves: Dictionary = get_serves(record["id"])
		if int(serves.get(need, 0)) <= 0:
			continue
		if only_connected and not is_connected_to_road(record):
			continue
		serving.append(record)
	serving.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return _serve_amount(a, need) > _serve_amount(b, need))
	return serving


## Shortest walk between two road cells along roads (4-directional),
## including both ends. Empty if either cell is not a road or they are not
## connected. A path from a cell to itself is just that cell.
func find_path(from_cell: Vector2i, to_cell: Vector2i) -> Array[Vector2i]:
	var path: Array[Vector2i] = []
	if not is_road(from_cell) or not is_road(to_cell):
		return path
	for point: Vector2i in _astar.get_id_path(from_cell, to_cell):
		path.append(point)
	return path


# --- Internals -----------------------------------------------------------------

func _serve_amount(record: Dictionary, need: String) -> int:
	return int(get_serves(record["id"]).get(need, 0))


## True if [param cell] (adjacent to the building) lies beyond its front edge.
func _is_on_front_side(building: Dictionary, cell: Vector2i, front: Vector2i) -> bool:
	var origin: Vector2i = building["cell"]
	var footprint: Vector2i = get_footprint_size(building["id"], building["rotation"])
	match front:
		Vector2i(0, 1):
			return cell.y == origin.y + footprint.y
		Vector2i(0, -1):
			return cell.y == origin.y - 1
		Vector2i(1, 0):
			return cell.x == origin.x + footprint.x
		_:
			return cell.x == origin.x - 1
