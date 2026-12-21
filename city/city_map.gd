## The city's map: the one place other systems ask about buildings, roads
## and paths (node in the city scene, group "city_map").
##
## Wraps a node-free [CityGrid] (cells, overlap, roads, pathfinding) with the
## game rules that need autoloads: unlock levels, cost via [code]Economy[/code],
## build xp, bulldoze refunds and persistence through [code]GameState.buildings[/code].
## The map always mirrors GameState: it rebuilds itself on
## [signal EventBus.game_loaded] and writes every change back through
## GameState's methods, so saving needs nothing extra.
##
## Finding it from another node in the city scene:
## [codeblock]
## var city_map: CityMap = CityMap.find_in_tree(get_tree())
## [/codeblock]
## Building records are [code]{"id": String, "cell": Vector2i, "rotation": int}[/code]
## where "cell" is the origin (top-left cell). Treat returned records as read-only.
## Tuning (district size, refund ratio, starting layout) is in data/city.json.
class_name CityMap
extends Node

## Emitted after any change to the map (place, move, remove, reload).
## Views and walkers should refresh; paths may have changed.
signal map_changed

## Height added to a building's data height for tap picking, so pitched
## roofs and tree crowns drawn above it still count (world units).
const PICK_ROOF_ALLOWANCE: float = 0.8

## Scene-tree group the map joins so other systems can find it.
const GROUP: StringName = &"city_map"

## Data table with city tuning (data/city.json).
const CITY_TABLE: String = "city"

## Walkway tuning: data/ambient.json "walkways".
const AMBIENT_TABLE: String = "ambient"
const WALKWAYS_KEY: String = "walkways"

## Key of this system's saved section in GameState.
const SYSTEM_KEY: String = "city"

## Saved flag: the starting layout has been placed for this city.
const SEEDED_FLAG: String = "starting_layout_placed"

## Used when city.json lacks a value.
const DEFAULT_DISTRICT_SIZE: Vector2i = Vector2i(24, 24)
const DEFAULT_REFUND_RATIO: float = 0.5

## Player-facing refusal reasons.
const REASON_LOCKED: String = "Unlocks at level %d"
const REASON_NOT_BUILDABLE: String = "Can't be built"
const REASON_CANNOT_AFFORD: String = "Not enough %s"
const REASON_NOT_REMOVABLE: String = "%s can be moved, but not removed"
const REASON_NOTHING_HERE: String = "Nothing to remove here"

var _grid: CityGrid
var _settings: Dictionary = {}
## Pavement network for the current roads (rebuilt lazily after a change).
var _walkways: Walkways


func _init() -> void:
	_settings = GameData.get_table(CITY_TABLE)
	_grid = CityGrid.new(_read_district_size(), _definitions_by_id())


func _ready() -> void:
	add_to_group(GROUP)
	EventBus.game_loaded.connect(_on_game_loaded)
	_on_game_loaded()


## The CityMap in [param tree] (the current city scene), or null outside the city.
static func find_in_tree(tree: SceneTree) -> CityMap:
	return tree.get_first_node_in_group(GROUP) as CityMap


# --- Geometry --------------------------------------------------------------------

## District size in cells.
func get_district_size() -> Vector2i:
	return _grid.size


## The underlying node-free grid (read-only use: queries, not mutations).
func get_grid() -> CityGrid:
	return _grid


## World position of the centre of [param cell], on the ground (y = 0).
## The district is centred on the world origin.
func cell_to_world(cell: Vector2i) -> Vector3:
	var half: Vector2 = Vector2(_grid.size) / 2.0
	return Vector3(cell.x + 0.5 - half.x, 0.0, cell.y + 0.5 - half.y) * PlaceholderArt.CELL_SIZE


## The cell containing [param world_position] (may be out of bounds; check
## with [method is_in_bounds]).
func world_to_cell(world_position: Vector3) -> Vector2i:
	var half: Vector2 = Vector2(_grid.size) / 2.0
	return Vector2i(
		floori(world_position.x / PlaceholderArt.CELL_SIZE + half.x),
		floori(world_position.z / PlaceholderArt.CELL_SIZE + half.y))


## World position of the centre of [param building]'s footprint, on the ground.
func get_building_world_centre(building: Dictionary) -> Vector3:
	var footprint: Vector2i = _grid.get_footprint_size(building["id"], building["rotation"])
	var corner: Vector3 = cell_to_world(building["cell"]) - Vector3(0.5, 0.0, 0.5) * PlaceholderArt.CELL_SIZE
	return corner + Vector3(footprint.x, 0.0, footprint.y) * PlaceholderArt.CELL_SIZE / 2.0


## The building (not a road) whose box the ray from [param ray_origin]
## along [param ray_direction] hits first, or {}. Taps use this rather
## than the ground cell under the finger, because the player taps what
## they see: the roof or front of a tall building is drawn over the cells
## behind it, so a ground-only pick would miss it (or pick a neighbour).
func pick_building(ray_origin: Vector3, ray_direction: Vector3) -> Dictionary:
	var best: Dictionary = {}
	var best_distance: float = INF
	for building: Dictionary in get_buildings():
		if _grid.is_road_building(building["id"]):
			continue
		var hit: Variant = get_building_pick_box(building).intersects_ray(ray_origin, ray_direction)
		if hit is Vector3 and ray_origin.distance_to(hit) < best_distance:
			best_distance = ray_origin.distance_to(hit)
			best = building
	return best


## Box used for tapping [param building]: its footprint, from the ground
## up to its data height plus [constant PICK_ROOF_ALLOWANCE] (roofs, trees).
func get_building_pick_box(building: Dictionary) -> AABB:
	var footprint: Vector2i = _grid.get_footprint_size(building["id"], building["rotation"])
	var size: Vector3 = Vector3(footprint.x, 0.0, footprint.y) * PlaceholderArt.CELL_SIZE
	size.y = float(get_definition(building).get("height", 0.0)) + PICK_ROOF_ALLOWANCE
	var centre: Vector3 = get_building_world_centre(building)
	return AABB(centre - Vector3(size.x, 0.0, size.z) / 2.0, size)


## World position of [param building]'s door (middle of its front edge).
func get_building_door_world(building: Dictionary) -> Vector3:
	var door: Vector2 = _grid.get_door_position(building)
	var half: Vector2 = Vector2(_grid.size) / 2.0
	return Vector3(door.x - half.x, 0.0, door.y - half.y) * PlaceholderArt.CELL_SIZE


## True if [param cell] is inside the district.
func is_in_bounds(cell: Vector2i) -> bool:
	return _grid.is_in_bounds(cell)


## True if [param cell] is inside the district and empty.
func is_cell_free(cell: Vector2i) -> bool:
	return _grid.is_cell_free(cell)


## True if a road covers [param cell].
func is_road(cell: Vector2i) -> bool:
	return _grid.is_road(cell)


# --- Catalogue rules ---------------------------------------------------------------

## True if the city level is high enough to build [param building_id]
## (or the debug "unlock everything" cheat is on).
func is_unlocked(building_id: String) -> bool:
	return DebugCheats.ignores_unlock_levels() or get_unlock_level(building_id) <= GameState.city_level


## City level at which [param building_id] unlocks.
func get_unlock_level(building_id: String) -> int:
	return int(GameData.get_building(building_id).get("unlock_level", 1))


## False for buildings the player can never place (e.g. the family house).
func is_buildable(building_id: String) -> bool:
	return bool(GameData.get_building(building_id).get("buildable", true))


## Cost to build [param building_id] (resource id -> amount).
func get_cost(building_id: String) -> Dictionary:
	return Dictionary(GameData.get_building(building_id).get("cost", {}))


## Catalogue tabs from data/city.json: [code][{"id", "label"}][/code].
func get_categories() -> Array[Dictionary]:
	var categories: Array[Dictionary] = []
	for entry: Variant in _settings.get("categories", []):
		if entry is Dictionary:
			categories.append(entry)
	return categories


## Buildable definitions in [param category], in data order.
func get_catalogue(category: String) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for definition: Dictionary in GameData.get_buildings():
		if String(definition.get("category", "")) == category and is_buildable(String(definition.get("id", ""))):
			entries.append(definition)
	return entries


# --- Placement -----------------------------------------------------------------------

## Whether the player may build [param building_id] at [param cell] (origin)
## with [param rotation]. Checks the grid, unlock level and cost. Being away
## from a road is allowed (the building just shows a warning until connected).
func can_place(building_id: String, cell: Vector2i, rotation: int = 0) -> CityGrid.PlacementCheck:
	var grid_check: CityGrid.PlacementCheck = _grid.check_placement(building_id, cell, rotation)
	if not grid_check.ok:
		return grid_check
	if not is_buildable(building_id):
		return CityGrid.PlacementCheck.refuse(REASON_NOT_BUILDABLE)
	if not is_unlocked(building_id):
		return CityGrid.PlacementCheck.refuse(REASON_LOCKED % get_unlock_level(building_id))
	var missing: String = _first_missing_resource(get_cost(building_id))
	if not missing.is_empty():
		return CityGrid.PlacementCheck.refuse(REASON_CANNOT_AFFORD % missing.to_lower())
	return grid_check


## Builds [param building_id] at [param cell]: spends the cost, records it in
## GameState and grants its build xp. Returns false (changing nothing) if
## [method can_place] refuses.
func place(building_id: String, cell: Vector2i, rotation: int = 0) -> bool:
	if not can_place(building_id, cell, rotation).ok:
		return false
	if not Economy.spend(get_cost(building_id)):
		return false
	_record_building(building_id, cell, rotation)
	var build_xp: int = int(GameData.get_building(building_id).get("build_xp", 0))
	if build_xp > 0:
		Economy.grant({GameData.XP_KEY: build_xp})
	_emit_map_changed()
	return true


## Whether the building with origin [param origin] may move to [param new_cell]
## with [param new_rotation] (it may overlap its own old spot). Moving is free.
func can_move(origin: Vector2i, new_cell: Vector2i, new_rotation: int) -> CityGrid.PlacementCheck:
	var building: Dictionary = _grid.get_building_at(origin)
	if building.is_empty() or building["cell"] != origin:
		return CityGrid.PlacementCheck.refuse(REASON_NOTHING_HERE)
	return _grid.check_placement(building["id"], new_cell, new_rotation, origin)


## Moves (and/or rotates) the building whose origin is [param origin].
## Free of charge. Returns false if [method can_move] refuses.
func move_building(origin: Vector2i, new_cell: Vector2i, new_rotation: int) -> bool:
	if not can_move(origin, new_cell, new_rotation).ok:
		return false
	var building_id: String = _grid.get_building_at(origin)["id"]
	_grid.remove_building(origin)
	GameState.remove_building_at(origin)
	_record_building(building_id, new_cell, new_rotation)
	_emit_map_changed()
	return true


## "" if [param building] may be bulldozed, else a player-facing reason.
func get_remove_refusal(building: Dictionary) -> String:
	if building.is_empty():
		return REASON_NOTHING_HERE
	var definition: Dictionary = GameData.get_building(building["id"])
	if not bool(definition.get("removable", true)):
		return REASON_NOT_REMOVABLE % String(definition.get("name", "This"))
	return ""


## What bulldozing [param building] gives back: its cost times the refund
## ratio from data/city.json, rounded down.
func get_refund(building: Dictionary) -> Dictionary:
	var ratio: float = float(_settings.get("refund_ratio", DEFAULT_REFUND_RATIO))
	var refund: Dictionary = {}
	var cost: Dictionary = get_cost(building.get("id", ""))
	for resource_id: Variant in cost:
		var amount: int = floori(int(cost[resource_id]) * ratio)
		if amount > 0:
			refund[resource_id] = amount
	return refund


## Bulldozes the building covering [param cell] (any of its cells) and pays
## the partial refund. Returns false if there is none or it can't be removed.
func remove(cell: Vector2i) -> bool:
	var building: Dictionary = _grid.get_building_at(cell)
	if not get_remove_refusal(building).is_empty():
		return false
	var refund: Dictionary = get_refund(building)
	_grid.remove_building(building["cell"])
	GameState.remove_building_at(building["cell"])
	Economy.grant(refund)
	_emit_map_changed()
	return true


# --- Queries for other systems (family etc.) ---------------------------------------------

## Every placed building record, roads included.
func get_buildings() -> Array[Dictionary]:
	return _grid.get_buildings()


## The building covering [param cell] (any cell of its footprint), or {}.
func get_building_at(cell: Vector2i) -> Dictionary:
	return _grid.get_building_at(cell)


## The definition (data/buildings.json entry) of a placed [param building].
func get_definition(building: Dictionary) -> Dictionary:
	return GameData.get_building(building.get("id", ""))


## What [param building] restores per standard visit (need id -> points).
## Usually its definition's "serves"; the family house's comes from the
## furniture in the home ([method HomeStore.get_home_serves]). Use this
## rather than reading "serves" from the definition.
func get_serves(building: Dictionary) -> Dictionary:
	return _grid.get_serves(String(building.get("id", "")))


## Re-reads the home's furniture so the family house serves what it now
## contains. Done automatically on load; call after changing the home
## while the city is open (it normally is not).
func refresh_home_serves() -> void:
	var home_id: String = String(_settings.get("family_home_building", ""))
	if not home_id.is_empty():
		_grid.set_serves_override(home_id, HomeStore.get_home_serves())


## Working buildings (road-connected where required) that serve
## [param need] ("hunger", "energy", "fun", "social", "comfort"), the ones
## restoring the most first. Entries are building records.
func get_buildings_serving(need: String) -> Array:
	return _grid.get_buildings_serving(need)


## The road cell a visitor enters [param building] from, or
## [constant CityGrid.NO_CELL] if it touches no road.
func get_building_entrance_cell(building: Dictionary) -> Vector2i:
	return _grid.get_entrance_cell(building)


## True if [param building] touches a road (or doesn't need one).
func is_connected_to_road(building: Dictionary) -> bool:
	return _grid.is_connected_to_road(building)


## Shortest route along roads between two road cells, both included.
## Empty if either is not a road or they are not joined. Typical use:
## [code]find_path(get_building_entrance_cell(home), get_building_entrance_cell(cafe))[/code].
func find_path(from_cell: Vector2i, to_cell: Vector2i) -> Array[Vector2i]:
	return _grid.find_path(from_cell, to_cell)


## Where people walk: the pavement network, zebra crossings and their
## right-of-way state for the current roads ([Walkways]). Rebuilt after
## every map change (the old one is dropped: walkers re-plan on
## [signal map_changed]). Turn a road decision ([method find_path]) into a
## walk with [method Walkways.route_to_point] / [method Walkways.route_to_cell].
func get_walkways() -> Walkways:
	if _walkways == null:
		_walkways = Walkways.new(_grid, GameData.get_table(AMBIENT_TABLE).get(WALKWAYS_KEY, {}))
	return _walkways


## The family's house record, or {} if it is missing.
func get_family_home() -> Dictionary:
	var home_id: String = String(_settings.get("family_home_building", ""))
	for building: Dictionary in _grid.get_buildings():
		if building["id"] == home_id:
			return building
	return {}


# --- Internals -----------------------------------------------------------------------

func _emit_map_changed() -> void:
	_walkways = null
	map_changed.emit()


func _on_game_loaded() -> void:
	refresh_home_serves()
	_rebuild_from_game_state()
	_ensure_starting_layout()
	_emit_map_changed()


func _rebuild_from_game_state() -> void:
	_grid.clear()
	for building: Dictionary in GameState.buildings:
		var check: CityGrid.PlacementCheck = _grid.check_placement(building["id"], building["cell"], building["rotation"])
		if not check.ok:
			# Data changed since the save (e.g. a bigger footprint); skip it
			# rather than corrupting the grid.
			push_warning("CityMap: skipping saved %s at %s (%s)" % [building["id"], building["cell"], check.reason])
			continue
		_grid.add_building(building["id"], building["cell"], building["rotation"])


## Places the free starting layout the first time a city is opened, so a
## new game is never an empty field. Never runs again for that save, even
## if the player later bulldozes everything.
func _ensure_starting_layout() -> void:
	var saved: Dictionary = GameState.get_system_data(SYSTEM_KEY)
	if bool(saved.get(SEEDED_FLAG, false)):
		return
	if GameState.buildings.is_empty():
		_place_starting_layout(_settings.get("starting_layout", {}))
	saved[SEEDED_FLAG] = true
	GameState.set_system_data(SYSTEM_KEY, saved)


func _place_starting_layout(layout: Dictionary) -> void:
	var roads: Dictionary = layout.get("roads", {})
	if not roads.is_empty():
		var from_cell: Vector2i = _cell_from_array(roads.get("from", [0, 0]))
		var to_cell: Vector2i = _cell_from_array(roads.get("to", [0, 0]))
		for cell: Vector2i in _straight_line(from_cell, to_cell):
			_place_free("road", cell, 0)
	for entry: Variant in layout.get("buildings", []):
		if entry is Dictionary:
			_place_free(String(entry.get("id", "")), _cell_from_array(entry.get("cell", [0, 0])), int(entry.get("rotation", 0)))


func _place_free(building_id: String, cell: Vector2i, rotation: int) -> void:
	if _grid.check_placement(building_id, cell, rotation).ok:
		_record_building(building_id, cell, rotation)


## Adds to both the grid and GameState (which saves it and emits building_placed).
func _record_building(building_id: String, cell: Vector2i, rotation: int) -> void:
	var record: Dictionary = _grid.add_building(building_id, cell, rotation)
	GameState.add_building(building_id, cell, record["rotation"])


## Cells from [param from_cell] to [param to_cell] along x first, then y.
static func _straight_line(from_cell: Vector2i, to_cell: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var step: Vector2i = (to_cell - from_cell).sign()
	var cell: Vector2i = from_cell
	cells.append(cell)
	while cell.x != to_cell.x:
		cell.x += step.x
		cells.append(cell)
	while cell.y != to_cell.y:
		cell.y += step.y
		cells.append(cell)
	return cells


## Name of the first resource in [param cost] the player can't afford, or "".
func _first_missing_resource(cost: Dictionary) -> String:
	# Economy decides affordability (it also knows about debug free costs).
	if Economy.can_afford(cost):
		return ""
	for resource_id: Variant in cost:
		if GameState.get_resource(String(resource_id)) < int(cost[resource_id]):
			return String(GameData.get_resource_definition(String(resource_id)).get("name", resource_id))
	return ""


func _read_district_size() -> Vector2i:
	var raw: Variant = _settings.get("district_size", [])
	if raw is Array and (raw as Array).size() >= 2:
		return Vector2i(int(raw[0]), int(raw[1]))
	return DEFAULT_DISTRICT_SIZE


static func _cell_from_array(values: Variant) -> Vector2i:
	if values is Array and (values as Array).size() >= 2:
		return Vector2i(int(values[0]), int(values[1]))
	return Vector2i.ZERO


static func _definitions_by_id() -> Dictionary:
	var definitions: Dictionary = {}
	for definition: Dictionary in GameData.get_buildings():
		definitions[String(definition.get("id", ""))] = definition
	return definitions
