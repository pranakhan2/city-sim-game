## Read-only access to the JSON game data in [code]res://data/[/code] (autoload "GameData").
##
## All tunable numbers (costs, rewards, level curve, building stats) live in
## JSON so designers can tweak them without touching code. This autoload loads
## the core files once at startup and offers typed lookups. Other systems can
## add their own data files and read them with [method get_table].
##
## Returned dictionaries/arrays are the cached originals for speed - treat them
## as read-only. Use [code].duplicate(true)[/code] if you need to modify one.
extends Node

## Folder that holds every data file.
const DATA_DIR: String = "res://data/"

## Grant/cost key that is not a resource but city experience.
const XP_KEY: String = "xp"

## Reward profile used when a mini-game names none or an unknown one.
const DEFAULT_REWARD_PROFILE: String = "default"

## Cache of every table loaded so far, keyed by file name without extension.
var _tables: Dictionary = {}

## Building definitions keyed by id, built from buildings.json.
var _buildings_by_id: Dictionary = {}

## Mini-game definitions keyed by id, built from minigames.json.
var _minigames_by_id: Dictionary = {}


func _ready() -> void:
	_index_buildings()
	_index_minigames()


# --- Generic access ----------------------------------------------------------

## Returns the parsed contents of [code]data/<table_name>.json[/code] (cached).
## Returns an empty dictionary (and logs an error) if the file is missing or
## invalid, so callers never crash on bad data.
func get_table(table_name: String) -> Dictionary:
	if not _tables.has(table_name):
		_tables[table_name] = load_json_file(DATA_DIR + table_name + ".json")
	return _tables[table_name]


## Parses a JSON file whose top level is an object. Returns {} on any problem.
## Public so tools and tests can read arbitrary JSON the same way.
static func load_json_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("GameData: missing data file %s" % path)
		return {}
	var text: String = FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		return parsed
	push_error("GameData: %s is not a JSON object" % path)
	return {}


# --- Resources ---------------------------------------------------------------

## All resource definitions in display order (id, name, icon_text, colour, starting_amount).
func get_resource_definitions() -> Array[Dictionary]:
	return _typed_dictionary_array(get_table("resources").get("resources", []))


## Resource ids in display order, e.g. ["coins", "materials", "supplies"].
func get_resource_ids() -> Array[String]:
	var ids: Array[String] = []
	for definition: Dictionary in get_resource_definitions():
		ids.append(String(definition.get("id", "")))
	return ids


## The definition of one resource, or {} if unknown.
func get_resource_definition(resource_id: String) -> Dictionary:
	for definition: Dictionary in get_resource_definitions():
		if definition.get("id", "") == resource_id:
			return definition
	return {}


## The purse a brand-new player starts with: resource id -> amount.
func get_starting_resources() -> Dictionary:
	var purse: Dictionary = {}
	for definition: Dictionary in get_resource_definitions():
		purse[String(definition.get("id", ""))] = int(definition.get("starting_amount", 0))
	return purse


# --- Levels ------------------------------------------------------------------

## Total xp needed to reach each level, index 0 = level 1 (always 0 xp).
func get_level_thresholds() -> Array[int]:
	var thresholds: Array[int] = []
	for entry: Dictionary in _typed_dictionary_array(get_table("levels").get("levels", [])):
		thresholds.append(int(entry.get("xp_required", 0)))
	if thresholds.is_empty():
		thresholds.append(0)
	return thresholds


## Highest level that exists in the curve.
func get_max_level() -> int:
	return get_level_thresholds().size()


## Highest level reachable without the full-game unlock.
func get_free_level_cap() -> int:
	return int(get_table("levels").get("free_level_cap", get_max_level()))


# --- Rewards -----------------------------------------------------------------

## The grant for earning [param stars] (1..3) under [param profile_id].
## Falls back to the default profile; returns a copy safe to modify.
func get_reward_for_stars(profile_id: String, stars: int) -> Dictionary:
	var profiles: Dictionary = get_table("rewards").get("profiles", {})
	var profile: Dictionary = profiles.get(profile_id, profiles.get(DEFAULT_REWARD_PROFILE, {}))
	var grants: Array = profile.get("stars", [])
	if grants.is_empty():
		return {}
	var index: int = clampi(stars, 1, grants.size()) - 1
	var grant: Dictionary = grants[index]
	return _to_int_values(grant)


## True if rewards.json contains a profile with this id.
func has_reward_profile(profile_id: String) -> bool:
	return get_table("rewards").get("profiles", {}).has(profile_id)


# --- Buildings ---------------------------------------------------------------

## Every building definition in file order.
func get_buildings() -> Array[Dictionary]:
	return _typed_dictionary_array(get_table("buildings").get("buildings", []))


## One building definition by id, or {} if unknown.
func get_building(building_id: String) -> Dictionary:
	return _buildings_by_id.get(building_id, {})


## Buildings the player may build at [param city_level].
func get_buildings_unlocked_at(city_level: int) -> Array[Dictionary]:
	var unlocked: Array[Dictionary] = []
	for building: Dictionary in get_buildings():
		if int(building.get("unlock_level", 1)) <= city_level:
			unlocked.append(building)
	return unlocked


# --- Mini-games --------------------------------------------------------------

## Every registered mini-game definition.
func get_minigames() -> Array[Dictionary]:
	return _typed_dictionary_array(get_table("minigames").get("minigames", []))


## One mini-game definition by id, or {} if it is not registered.
func get_minigame(minigame_id: String) -> Dictionary:
	return _minigames_by_id.get(minigame_id, {})


## The reward profile id for a mini-game (default profile if unregistered).
func get_minigame_reward_profile(minigame_id: String) -> String:
	return String(get_minigame(minigame_id).get("reward_profile", DEFAULT_REWARD_PROFILE))


# --- Internals ---------------------------------------------------------------

func _index_buildings() -> void:
	_buildings_by_id.clear()
	for building: Dictionary in get_buildings():
		_buildings_by_id[String(building.get("id", ""))] = building


func _index_minigames() -> void:
	_minigames_by_id.clear()
	for minigame: Dictionary in get_minigames():
		_minigames_by_id[String(minigame.get("id", ""))] = minigame


## JSON arrays are untyped; this filters to dictionaries so callers get a typed array.
static func _typed_dictionary_array(values: Variant) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if values is Array:
		for value: Variant in values:
			if value is Dictionary:
				result.append(value)
	return result


## JSON numbers parse as floats; game amounts are whole numbers.
static func _to_int_values(source: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for key: Variant in source:
		result[String(key)] = int(source[key])
	return result
