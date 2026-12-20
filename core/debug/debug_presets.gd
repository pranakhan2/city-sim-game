## Ready-made test saves for the debug panel (static, node-free).
##
## Each preset is built in code as a normal [code]GameState.to_save_dict()[/code]
## dictionary, so it loads through the same path as a real save and stays
## valid when the data files change: buildings are laid out on a scratch
## [CityGrid] with the real footprints and only kept where the grid accepts
## them, levels come from data/levels.json and amounts from
## data/resources.json. The family is left empty, so the city moves the
## data's starting family in exactly as for a new game.
##
## Presets:
## - [constant FRESH]: a brand-new game (onboarding included).
## - [constant SMALL_TOWN]: level 2, one street with a handful of buildings.
## - [constant BIG_CITY]: level 6 (full game), a street grid filled with
##   everything unlocked by then.
## - [constant END_GAME]: level 8 (full game), a full grid and a large purse.
class_name DebugPresets
extends RefCounted

## Preset ids, in menu order.
const FRESH: String = "fresh"
const SMALL_TOWN: String = "small_town"
const BIG_CITY: String = "big_city"
const END_GAME: String = "end_game"

## Menu names.
const NAMES: Dictionary = {
	FRESH: "Fresh game",
	SMALL_TOWN: "Small town (level 2)",
	BIG_CITY: "Big city (level 6)",
	END_GAME: "End game (level 8, rich)",
}

## City level each preset starts at.
const LEVELS: Dictionary = {SMALL_TOWN: 2, BIG_CITY: 6, END_GAME: 8}

## Resources each preset holds (resource id -> amount); missing ids get the
## data's starting amount.
const PURSES: Dictionary = {
	SMALL_TOWN: {"coins": 600, "materials": 40, "supplies": 20},
	BIG_CITY: {"coins": 3000, "materials": 200, "supplies": 120},
	END_GAME: {"coins": 99999, "materials": 9999, "supplies": 9999},
}

## The small town: one street (from, to) with these buildings along it.
const SMALL_TOWN_ROAD_ROW: int = 13
const SMALL_TOWN_ROAD_FROM_X: int = 5
const SMALL_TOWN_ROAD_TO_X: int = 18
const SMALL_TOWN_BUILDINGS: Array[String] = ["cafe", "park", "library", "cottage", "grocer", "tree", "flower_bed"]

## The big grids: rows of east-west streets joined by a street down each
## side. Buildings face the street from both sides (doors south above it,
## north below it).
const GRID_ROAD_ROWS: Array[int] = [4, 10, 16, 22]
const GRID_SIDE_MARGIN: int = 1
## The family house goes on this street at this column.
const HOUSE_ROAD_ROW: int = 10
const HOUSE_COLUMN: int = 10

## Building ids never placed by the filler (the house is placed on its own).
const ROAD_ID: String = "road"
const HOUSE_ID: String = "house"

## Quarter turns: door facing +y (south) and -y (north).
const ROTATION_DOOR_SOUTH: int = 0
const ROTATION_DOOR_NORTH: int = 2

## Onboarding section of a played save (the guide is over).
const ONBOARDING_DONE: Dictionary = {"step": 0, "finished": true, "skipped": true}


## Preset ids in menu order.
static func get_preset_ids() -> Array[String]:
	return [FRESH, SMALL_TOWN, BIG_CITY, END_GAME]


## The menu name of [param preset_id].
static func get_preset_name(preset_id: String) -> String:
	return String(NAMES.get(preset_id, preset_id))


## A complete save file payload (same shape SaveManager writes).
static func build_save_payload(preset_id: String) -> Dictionary:
	return {
		"version": SaveManager.SAVE_VERSION,
		"saved_at": int(Time.get_unix_time_from_system()),
		"state": build_state(preset_id),
	}


## The [code]state[/code] part of a save for [param preset_id]
## ({} for an unknown id).
static func build_state(preset_id: String) -> Dictionary:
	if preset_id == FRESH:
		return _fresh_state()
	if not LEVELS.has(preset_id):
		return {}
	var level: int = int(LEVELS[preset_id])
	var grid: CityGrid = _new_grid()
	if preset_id == SMALL_TOWN:
		_lay_small_town(grid)
	else:
		_lay_street_grid(grid, level)
	var full_game: bool = level > GameData.get_free_level_cap()
	return {
		"resources": _purse(PURSES.get(preset_id, {})),
		"city_xp": _xp_for_level(level),
		"buildings": _saved_buildings(grid),
		"family": [],
		"full_game_unlocked": full_game,
		"systems": {
			CityMap.SYSTEM_KEY: {CityMap.SEEDED_FLAG: true, "announced_level": level},
			"onboarding": ONBOARDING_DONE.duplicate(),
		},
	}


# --- Building the layouts ------------------------------------------------------------

## A new game's state: the starting purse and nothing else (the city lays
## out its starting street when it first opens).
static func _fresh_state() -> Dictionary:
	return {
		"resources": GameData.get_starting_resources(),
		"city_xp": 0,
		"buildings": [],
		"family": [],
		"full_game_unlocked": false,
		"systems": {},
	}


static func _new_grid() -> CityGrid:
	var definitions: Dictionary = {}
	for definition: Dictionary in GameData.get_buildings():
		definitions[String(definition.get("id", ""))] = definition
	var raw: Array = GameData.get_table("city").get("district_size", [24, 24])
	return CityGrid.new(Vector2i(int(raw[0]), int(raw[1])), definitions)


static func _lay_small_town(grid: CityGrid) -> void:
	_lay_road(grid, Vector2i(SMALL_TOWN_ROAD_FROM_X, SMALL_TOWN_ROAD_ROW), Vector2i(SMALL_TOWN_ROAD_TO_X, SMALL_TOWN_ROAD_ROW))
	_place_house(grid, SMALL_TOWN_ROAD_ROW)
	_fill_street(grid, SMALL_TOWN_ROAD_ROW, SMALL_TOWN_ROAD_FROM_X, SMALL_TOWN_ROAD_TO_X, SMALL_TOWN_BUILDINGS)


static func _lay_street_grid(grid: CityGrid, level: int) -> void:
	var left: int = GRID_SIDE_MARGIN
	var right: int = grid.size.x - 1 - GRID_SIDE_MARGIN
	var rows: Array[int] = []
	for row: int in GRID_ROAD_ROWS:
		if row < grid.size.y:
			rows.append(row)
	for row: int in rows:
		_lay_road(grid, Vector2i(left, row), Vector2i(right, row))
	if rows.size() > 1:
		_lay_road(grid, Vector2i(left, rows[0]), Vector2i(left, rows[rows.size() - 1]))
		_lay_road(grid, Vector2i(right, rows[0]), Vector2i(right, rows[rows.size() - 1]))
	_place_house(grid, HOUSE_ROAD_ROW)
	var ids: Array[String] = _unlocked_building_ids(level)
	for row: int in rows:
		_fill_street(grid, row, left + 1, right - 1, ids)


## A straight road from [param from] to [param to] (same row or column).
static func _lay_road(grid: CityGrid, from: Vector2i, to: Vector2i) -> void:
	var step: Vector2i = (to - from).sign()
	var cell: Vector2i = from
	while true:
		if grid.check_placement(ROAD_ID, cell, 0).ok:
			grid.add_building(ROAD_ID, cell)
		if cell == to:
			break
		cell += step


static func _place_house(grid: CityGrid, road_row: int) -> void:
	var depth: int = grid.get_footprint_size(HOUSE_ID, ROTATION_DOOR_SOUTH).y
	var origin: Vector2i = Vector2i(HOUSE_COLUMN, road_row - depth)
	if grid.check_placement(HOUSE_ID, origin, ROTATION_DOOR_SOUTH).ok:
		grid.add_building(HOUSE_ID, origin, ROTATION_DOOR_SOUTH)


## Lines both sides of the street on [param road_row] (columns
## [param from_x]..[param to_x]) with [param ids], cycling through them and
## skipping any spot the grid refuses.
static func _fill_street(grid: CityGrid, road_row: int, from_x: int, to_x: int, ids: Array[String]) -> void:
	if ids.is_empty():
		return
	var next_index: int = 0
	for rotation: int in [ROTATION_DOOR_SOUTH, ROTATION_DOOR_NORTH]:
		var x: int = from_x
		while x <= to_x:
			var placed_width: int = 0
			# Try each id once at this spot, starting from the next in turn.
			for attempt: int in ids.size():
				var building_id: String = ids[(next_index + attempt) % ids.size()]
				var footprint: Vector2i = grid.get_footprint_size(building_id, rotation)
				var origin_y: int = road_row - footprint.y if rotation == ROTATION_DOOR_SOUTH else road_row + 1
				var origin: Vector2i = Vector2i(x, origin_y)
				if x + footprint.x - 1 <= to_x and grid.check_placement(building_id, origin, rotation).ok:
					grid.add_building(building_id, origin, rotation)
					placed_width = footprint.x
					next_index = (next_index + attempt + 1) % ids.size()
					break
			x += maxi(placed_width, 1)


## Buildable ids unlocked by [param level] (roads and the house excluded),
## biggest footprint first so large buildings get the open spots.
static func _unlocked_building_ids(level: int) -> Array[String]:
	var definitions: Array[Dictionary] = []
	for definition: Dictionary in GameData.get_buildings_unlocked_at(level):
		var building_id: String = String(definition.get("id", ""))
		if building_id == ROAD_ID or building_id == HOUSE_ID or not bool(definition.get("buildable", true)):
			continue
		definitions.append(definition)
	definitions.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return _footprint_area(a) > _footprint_area(b))
	var ids: Array[String] = []
	for definition: Dictionary in definitions:
		ids.append(String(definition.get("id", "")))
	return ids


static func _footprint_area(definition: Dictionary) -> int:
	var footprint: Array = definition.get("footprint", [1, 1])
	return int(footprint[0]) * int(footprint[1])


# --- Converting to save data ---------------------------------------------------------

static func _saved_buildings(grid: CityGrid) -> Array:
	var saved: Array = []
	for building: Dictionary in grid.get_buildings():
		var cell: Vector2i = building["cell"]
		saved.append({"id": building["id"], "cell": [cell.x, cell.y], "rotation": int(building.get("rotation", 0))})
	return saved


static func _purse(amounts: Dictionary) -> Dictionary:
	var purse: Dictionary = GameData.get_starting_resources()
	for resource_id: Variant in amounts:
		purse[String(resource_id)] = int(amounts[resource_id])
	return purse


## Total xp at the start of [param level] (clamped to the curve).
static func _xp_for_level(level: int) -> int:
	var thresholds: Array[int] = GameData.get_level_thresholds()
	return thresholds[clampi(level, 1, thresholds.size()) - 1]
