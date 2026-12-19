## The furniture placed in the family home: a small floor grid and what
## stands where - no nodes, no autoloads (smoke-tested in tests/test_home.gd).
##
## It reuses the city's node-free [CityGrid] for footprints, rotation and
## overlap, because furniture follows exactly the same rules as buildings
## (a [w, d] footprint, origin = top-left cell, quarter-turn rotation with
## the front on the +y side at rotation 0). Roads never appear here, so
## the grid's road features are simply unused.
##
## Records have the same shape as city buildings:
## [code]{"id": String, "cell": Vector2i, "rotation": int}[/code].
## Saved form ([method to_save_data]):
## [code]{"furniture": [{"id": "sofa", "cell": [2, 3], "rotation": 1}, ...]}[/code]
## (cells as [x, y] arrays so it is JSON-friendly). [method from_save_data]
## gives a home with no saved furniture list the starter set, so new games
## and saves from before the home existed both start furnished.
##
## Cells run (0, 0)..(size - 1): x grows east (+x), y grows south (+z).
## The walls stand along the north (y = 0) and west (x = 0) edges.
class_name HomeLayout
extends RefCounted

## Returned when there is no suitable cell.
const NO_CELL: Vector2i = CityGrid.NO_CELL

## Key of the furniture list in the saved data.
const SAVE_KEY_FURNITURE: String = "furniture"

## Player-facing refusals.
const REASON_UNKNOWN: String = "Unknown item"
const REASON_OUT_OF_ROOM: String = "It doesn't fit there"
const REASON_OCCUPIED: String = "Something is already here"

## Floor size in cells.
var size: Vector2i

var _grid: CityGrid


## An empty room of [param room_size] cells. [param definitions] maps
## furniture id -> its data/furniture.json entry (footprint is what counts).
func _init(room_size: Vector2i, definitions: Dictionary) -> void:
	size = room_size
	_grid = CityGrid.new(room_size, definitions)


## A layout from saved [param data] (see the class description). With no
## saved furniture list at all, [param starter_set] (data/home.json
## "starter_set" entries) is placed instead. Entries that no longer fit
## (unknown id, data changed) are skipped rather than corrupting the room.
static func from_save_data(data: Dictionary, room_size: Vector2i, definitions: Dictionary, starter_set: Array) -> HomeLayout:
	var layout: HomeLayout = HomeLayout.new(room_size, definitions)
	var entries: Variant = data.get(SAVE_KEY_FURNITURE)
	if not (entries is Array):
		entries = starter_set
	for entry: Variant in entries:
		if not (entry is Dictionary):
			continue
		var item_id: String = String(entry.get("id", ""))
		var cell: Vector2i = _cell_from_array(entry.get("cell", []))
		var rotation: int = int(entry.get("rotation", 0))
		if layout.check_placement(item_id, cell, rotation).ok:
			layout.add(item_id, cell, rotation)
	return layout


## The JSON-friendly saved form of this layout.
func to_save_data() -> Dictionary:
	var saved: Array = []
	for item: Dictionary in get_items():
		var cell: Vector2i = item["cell"]
		saved.append({"id": item["id"], "cell": [cell.x, cell.y], "rotation": item["rotation"]})
	return {SAVE_KEY_FURNITURE: saved}


# --- Definitions and footprints ---------------------------------------------------

## The definition of [param item_id] ({} if unknown).
func get_definition(item_id: String) -> Dictionary:
	return _grid.get_definition(item_id)


## Width/depth in cells of [param item_id] after [param rotation] quarter turns.
func get_footprint_size(item_id: String, rotation: int) -> Vector2i:
	return _grid.get_footprint_size(item_id, rotation)


## Cells an item would cover with its origin at [param origin].
func get_footprint_cells(item_id: String, origin: Vector2i, rotation: int) -> Array[Vector2i]:
	return _grid.get_footprint_cells(item_id, origin, rotation)


## Cells covered by a placed [param item] record.
func get_item_cells(item: Dictionary) -> Array[Vector2i]:
	return _grid.get_building_cells(item)


## [param origin] moved just enough to keep the footprint inside the room.
func clamp_origin(item_id: String, origin: Vector2i, rotation: int) -> Vector2i:
	var limit: Vector2i = size - get_footprint_size(item_id, rotation)
	return Vector2i(clampi(origin.x, 0, maxi(limit.x, 0)), clampi(origin.y, 0, maxi(limit.y, 0)))


## True if [param cell] is on the floor.
func is_in_room(cell: Vector2i) -> bool:
	return _grid.is_in_bounds(cell)


# --- Placing, moving, removing -----------------------------------------------------

## Whether [param item_id] fits at [param origin] / [param rotation]. The
## item whose origin is [param ignore_origin] is treated as absent, so an
## item being moved may overlap its own old spot. Cost and unlock level
## are not checked here (see [HomeStore]).
func check_placement(item_id: String, origin: Vector2i, rotation: int, ignore_origin: Vector2i = NO_CELL) -> CityGrid.PlacementCheck:
	var check: CityGrid.PlacementCheck = _grid.check_placement(item_id, origin, rotation, ignore_origin)
	if check.ok:
		return check
	# Friendlier wording for a room than the city's.
	match check.reason:
		CityGrid.REASON_UNKNOWN:
			return CityGrid.PlacementCheck.refuse(REASON_UNKNOWN)
		CityGrid.REASON_OUT_OF_BOUNDS:
			return CityGrid.PlacementCheck.refuse(REASON_OUT_OF_ROOM)
	return CityGrid.PlacementCheck.refuse(REASON_OCCUPIED)


## Adds an item without checking (call [method check_placement] first).
## Returns the stored record.
func add(item_id: String, origin: Vector2i, rotation: int = 0) -> Dictionary:
	return _grid.add_building(item_id, origin, rotation)


## Removes the item whose origin is [param origin]; returns its record or {}.
func remove(origin: Vector2i) -> Dictionary:
	return _grid.remove_building(origin)


## Moves (and/or turns) the item at [param origin]. Returns false, changing
## nothing, if it does not fit at the new spot.
func move(origin: Vector2i, new_origin: Vector2i, new_rotation: int) -> bool:
	var item: Dictionary = get_item_with_origin(origin)
	if item.is_empty() or not check_placement(item["id"], new_origin, new_rotation, origin).ok:
		return false
	remove(origin)
	add(item["id"], new_origin, new_rotation)
	return true


# --- Queries -------------------------------------------------------------------------

## Every placed item record, sorted by origin (rows, then columns) so the
## order is stable between runs.
func get_items() -> Array[Dictionary]:
	var items: Array[Dictionary] = _grid.get_buildings()
	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var cell_a: Vector2i = a["cell"]
		var cell_b: Vector2i = b["cell"]
		return cell_a.y < cell_b.y or (cell_a.y == cell_b.y and cell_a.x < cell_b.x))
	return items


## Ids of every placed item (for [method HomeComfort.compute_serves]).
func get_item_ids() -> Array[String]:
	var ids: Array[String] = []
	for item: Dictionary in get_items():
		ids.append(String(item["id"]))
	return ids


## The item covering [param cell] (any cell of its footprint), or {}.
func get_item_at(cell: Vector2i) -> Dictionary:
	return _grid.get_building_at(cell)


## The item whose origin is exactly [param origin], or {}.
func get_item_with_origin(origin: Vector2i) -> Dictionary:
	var item: Dictionary = get_item_at(origin)
	return item if not item.is_empty() and item["cell"] == origin else {}


## True if [param cell] is on the floor and nothing stands on it.
func is_cell_free(cell: Vector2i) -> bool:
	return _grid.is_cell_free(cell)


## A free floor cell for someone to stand by [param item]: in front of it
## first (closest to the middle of its front edge), then beside it. Cells
## in [param taken] are skipped. [constant NO_CELL] if it is boxed in.
func find_spot_near(item: Dictionary, taken: Array[Vector2i]) -> Vector2i:
	var door: Vector2 = _grid.get_door_position(item)
	var front: Vector2i = CityGrid.get_front_direction(item["rotation"])
	var best: Vector2i = NO_CELL
	var best_score: float = INF
	for cell: Vector2i in _grid.get_adjacent_cells(item):
		if not is_cell_free(cell) or taken.has(cell):
			continue
		var score: float = (Vector2(cell) + Vector2(0.5, 0.5)).distance_to(door)
		var offset: Vector2 = Vector2(cell) + Vector2(0.5, 0.5) - door
		if offset.dot(Vector2(front)) <= 0.0:
			# Behind or beside the front edge: only if nothing in front is free.
			score += float(size.x + size.y)
		if score < best_score:
			best_score = score
			best = cell
	return best


## The free cell nearest the middle of the room that is not in
## [param taken], or [constant NO_CELL] if the floor is full.
func find_free_cell(taken: Array[Vector2i]) -> Vector2i:
	var middle: Vector2 = Vector2(size) / 2.0
	var best: Vector2i = NO_CELL
	var best_distance: float = INF
	for y: int in size.y:
		for x: int in size.x:
			var cell: Vector2i = Vector2i(x, y)
			if not is_cell_free(cell) or taken.has(cell):
				continue
			var distance: float = (Vector2(cell) + Vector2(0.5, 0.5)).distance_to(middle)
			if distance < best_distance:
				best_distance = distance
				best = cell
	return best


static func _cell_from_array(values: Variant) -> Vector2i:
	if values is Array and (values as Array).size() >= 2:
		return Vector2i(int(values[0]), int(values[1]))
	return NO_CELL
