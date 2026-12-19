## The single source of truth for everything that gets saved (autoload "GameState").
##
## Holds resources, city level/xp, placed buildings, the family, the
## full-game unlock flag and free-form per-system sections. Every mutator
## emits the matching EventBus signal plus [signal EventBus.state_changed],
## which SaveManager turns into a debounced autosave.
##
## Rules for other systems:
## - Spend/grant resources through [code]Economy[/code], not here.
## - Read freely; write only through the public methods below.
## - Need extra saved data? Use [method get_system_data] / [method set_system_data]
##   with your own key (e.g. "home") instead of adding fields here.
extends Node

## Current resource balances: resource id -> amount (never negative).
var resources: Dictionary = {}

## Total city experience ever earned.
var city_xp: int = 0

## Current city level (1-based). Derived from [member city_xp], the level
## curve and the free-version cap; never set it directly.
var city_level: int = 1

## Placed buildings. Each entry: [code]{"id": String, "cell": Vector2i, "rotation": int}[/code]
## where cell is the building's origin (top-left) grid cell and rotation is
## the number of 90-degree turns (0-3).
var buildings: Array[Dictionary] = []

## Family members. The family system owns the shape of each entry; it must
## contain only JSON-friendly values (no Vector2i etc.) because it is saved as-is.
var family: Array[Dictionary] = []

## True once the one-time purchase has been made.
var full_game_unlocked: bool = false

## Free-form saved sections owned by individual systems, keyed by system name.
## Values must be JSON-friendly.
var _system_data: Dictionary = {}


func _ready() -> void:
	reset_to_new_game()


# --- Whole-state lifecycle ---------------------------------------------------

## Replaces the state with a brand-new game (starting purse from data/resources.json).
## Emits game_loaded so views rebuild, and state_changed so it gets saved.
func reset_to_new_game() -> void:
	resources = GameData.get_starting_resources()
	city_xp = 0
	city_level = 1
	buildings.clear()
	family.clear()
	full_game_unlocked = false
	_system_data.clear()
	_announce_whole_state_replaced()


## Serialises the state to a JSON-friendly dictionary (no version field;
## SaveManager adds that).
func to_save_dict() -> Dictionary:
	var saved_buildings: Array[Dictionary] = []
	for building: Dictionary in buildings:
		var cell: Vector2i = building["cell"]
		saved_buildings.append({
			"id": building["id"],
			"cell": [cell.x, cell.y],
			"rotation": building.get("rotation", 0),
		})
	return {
		"resources": resources.duplicate(),
		"city_xp": city_xp,
		"buildings": saved_buildings,
		"family": family.duplicate(true),
		"full_game_unlocked": full_game_unlocked,
		"systems": _system_data.duplicate(true),
	}


## Replaces the state with data produced by [method to_save_dict].
## Missing fields fall back to new-game values, so older saves still load.
func load_from_save_dict(data: Dictionary) -> void:
	resources = GameData.get_starting_resources()
	var saved_resources: Dictionary = data.get("resources", {})
	for resource_id: Variant in saved_resources:
		resources[String(resource_id)] = maxi(0, int(saved_resources[resource_id]))
	city_xp = maxi(0, int(data.get("city_xp", 0)))
	full_game_unlocked = bool(data.get("full_game_unlocked", false))
	city_level = _level_for_xp(city_xp)
	buildings.clear()
	for entry: Variant in data.get("buildings", []):
		if entry is Dictionary:
			buildings.append(_building_from_save(entry))
	family.clear()
	for member: Variant in data.get("family", []):
		if member is Dictionary:
			family.append(member)
	var systems: Variant = data.get("systems", {})
	_system_data = systems if systems is Dictionary else {}
	_announce_whole_state_replaced()


# --- Resources (Economy is the intended caller) -----------------------------

## Balance of one resource (0 if unknown).
func get_resource(resource_id: String) -> int:
	return int(resources.get(resource_id, 0))


## Adds (or, with negative values, removes) resources. Balances are clamped at 0.
## Intended for Economy only - gameplay code should use Economy.spend/grant
## so affordability is checked. Keys that are not resources (e.g. "xp") are ignored.
func apply_resource_delta(delta: Dictionary) -> void:
	var changed: bool = false
	for key: Variant in delta:
		var resource_id: String = String(key)
		if resource_id == GameData.XP_KEY:
			continue
		var new_amount: int = maxi(0, get_resource(resource_id) + int(delta[key]))
		if new_amount != get_resource(resource_id):
			resources[resource_id] = new_amount
			changed = true
	if changed:
		EventBus.resources_changed.emit(resources.duplicate())
		EventBus.state_changed.emit()


# --- City level / xp ---------------------------------------------------------

## Adds city experience and levels up if a threshold is crossed.
func add_xp(amount: int) -> void:
	if amount <= 0:
		return
	city_xp += amount
	_refresh_level()
	EventBus.state_changed.emit()


## 0..1 progress from the current level's threshold to the next one.
## Returns 1.0 at the max level or when capped by the free version.
func get_level_progress() -> float:
	var thresholds: Array[int] = GameData.get_level_thresholds()
	if city_level >= _effective_max_level():
		return 1.0
	var current_floor: int = thresholds[city_level - 1]
	var next_floor: int = thresholds[city_level]
	return clampf(float(city_xp - current_floor) / float(next_floor - current_floor), 0.0, 1.0)


## True when the free version's level cap is what stops the level rising
## (not unlocked, at the cap, and the full game has higher levels). UI uses
## it to say so instead of showing an xp bar that silently stops.
func is_at_free_level_cap() -> bool:
	var cap: int = GameData.get_free_level_cap()
	return not full_game_unlocked and city_level >= cap and cap < GameData.get_max_level()


## Xp still needed to reach the next level (0 if there is no next level).
func get_xp_to_next_level() -> int:
	if city_level >= _effective_max_level():
		return 0
	return GameData.get_level_thresholds()[city_level] - city_xp


# --- Full-game unlock --------------------------------------------------------

## Records the one-time purchase. Unlocking can raise the level immediately
## because xp kept accumulating while capped.
func set_full_game_unlocked(unlocked: bool) -> void:
	if unlocked == full_game_unlocked:
		return
	full_game_unlocked = unlocked
	EventBus.full_game_unlock_changed.emit(unlocked)
	_refresh_level()
	EventBus.state_changed.emit()


# --- Buildings ---------------------------------------------------------------

## Records a placed building. Validation (cost, overlap, roads) is the city
## system's job; this only stores it and emits building_placed.
func add_building(building_id: String, cell: Vector2i, rotation: int = 0) -> void:
	buildings.append({"id": building_id, "cell": cell, "rotation": rotation})
	EventBus.building_placed.emit(building_id, cell)
	EventBus.state_changed.emit()


## Removes the building whose origin is [param cell]. Returns false if none.
func remove_building_at(cell: Vector2i) -> bool:
	for index: int in buildings.size():
		if buildings[index]["cell"] == cell:
			buildings.remove_at(index)
			EventBus.building_removed.emit(cell)
			EventBus.state_changed.emit()
			return true
	return false


## The building entry whose origin is [param cell], or {} if none.
func get_building_at(cell: Vector2i) -> Dictionary:
	for building: Dictionary in buildings:
		if building["cell"] == cell:
			return building
	return {}


# --- Family ------------------------------------------------------------------

## Replaces the family list (entries must be JSON-friendly) and marks state dirty.
## The family system emits its own need_changed signals.
func set_family(members: Array[Dictionary]) -> void:
	family = members.duplicate(true)
	EventBus.state_changed.emit()


# --- Per-system sections -----------------------------------------------------

## The saved section for [param system_key] (copy; {} if none yet).
func get_system_data(system_key: String) -> Dictionary:
	return Dictionary(_system_data.get(system_key, {})).duplicate(true)


## Stores a JSON-friendly section for [param system_key] and marks state dirty.
func set_system_data(system_key: String, data: Dictionary) -> void:
	_system_data[system_key] = data.duplicate(true)
	EventBus.state_changed.emit()


## Call after mutating [member family] or other fields in place, so the
## change is autosaved.
func mark_dirty() -> void:
	EventBus.state_changed.emit()


# --- Internals ---------------------------------------------------------------

func _announce_whole_state_replaced() -> void:
	EventBus.resources_changed.emit(resources.duplicate())
	EventBus.city_level_changed.emit(city_level)
	EventBus.city_xp_changed.emit(city_xp, get_level_progress())
	EventBus.game_loaded.emit()
	EventBus.state_changed.emit()


func _refresh_level() -> void:
	var new_level: int = _level_for_xp(city_xp)
	var level_changed: bool = new_level != city_level
	city_level = new_level
	if level_changed:
		EventBus.city_level_changed.emit(city_level)
	EventBus.city_xp_changed.emit(city_xp, get_level_progress())


func _level_for_xp(xp: int) -> int:
	var thresholds: Array[int] = GameData.get_level_thresholds()
	var level: int = 1
	for index: int in thresholds.size():
		if xp >= thresholds[index]:
			level = index + 1
	return mini(level, _effective_max_level())


func _effective_max_level() -> int:
	if full_game_unlocked:
		return GameData.get_max_level()
	return mini(GameData.get_free_level_cap(), GameData.get_max_level())


func _building_from_save(entry: Dictionary) -> Dictionary:
	var cell_array: Array = entry.get("cell", [0, 0])
	var cell: Vector2i = Vector2i(int(cell_array[0]), int(cell_array[1])) if cell_array.size() >= 2 else Vector2i.ZERO
	return {
		"id": String(entry.get("id", "")),
		"cell": cell,
		"rotation": int(entry.get("rotation", 0)),
	}
