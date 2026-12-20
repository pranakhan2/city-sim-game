## The "where can I play?" answers behind the HUD's Games list: for every
## registered mini-game, where it is hosted in this city and what the
## player can do about it (play now, go there, build the host first, or
## wait for the full game).
##
## Plain object over the [CityMap] API (no nodes); city.gd turns its
## entries into the [GamesList] panel and runs the actions.
class_name GamesDirectory
extends RefCounted

## What the list's main button does for an entry.
enum Action { NONE, PLAY, BUILD }

## Player-facing texts.
const STATUS_PLAY: String = "Play now at the %s"
const STATUS_PLAY_MANY: String = "Play now - %d places host it"
const STATUS_NEEDS_ROAD: String = "The %s needs a road to open"
const STATUS_FULL_GAME: String = "Full game only"
const STATUS_BUILD: String = "Build the %s first"
const STATUS_BUILD_LOCKED: String = "Build the %s first - unlocks at level %d"
const STATUS_BUILD_COST: String = "Build the %s first - needs %s"
const COST_ENTRY: String = "%d %s"
const PLAY_TEXT: String = "Play"
const BUILD_TEXT: String = "Build"
const GO_TEXT: String = "Go"
const GO_MANY_TEXT: String = "Go (%d)"

var _city_map: CityMap


func _init(city_map: CityMap) -> void:
	_city_map = city_map


## One entry per registered mini-game, in registry order:
## [code]{"id", "title", "host_id", "host_name", "status", "icon_state"
## (MinigameIcon.State), "action" (Action), "action_text",
## "action_enabled", "host_count", "go_text"}[/code]. "host_count" > 0
## means it is placed and the list offers Go.
func get_entries() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for minigame: Dictionary in GameData.get_minigames():
		entries.append(_entry_for(minigame))
	return entries


## Placed buildings hosting [param minigame_id], nearest to
## [param focus] first.
func get_hosts(minigame_id: String, focus: Vector3) -> Array[Dictionary]:
	var hosts: Array[Dictionary] = []
	for building: Dictionary in _city_map.get_buildings():
		if String(_city_map.get_definition(building).get("hosted_minigame", "")) == minigame_id:
			hosts.append(building)
	hosts.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return _city_map.get_building_world_centre(a).distance_squared_to(focus) < _city_map.get_building_world_centre(b).distance_squared_to(focus))
	return hosts


## Which host "Go" should fly to: the one nearest [param focus], or, if
## [param current] (the building whose card is open) is one of them, the
## next one along - so pressing Go again cycles through every copy.
## {} if none is placed.
func next_host(minigame_id: String, focus: Vector3, current: Dictionary) -> Dictionary:
	var hosts: Array[Dictionary] = get_hosts(minigame_id, focus)
	if hosts.is_empty():
		return {}
	var index: int = hosts.find(current)
	return hosts[(index + 1) % hosts.size()] if index >= 0 else hosts[0]


## True if some placed host of [param minigame_id] is open (on a road)
## and the game is not locked.
func can_play(minigame_id: String) -> bool:
	if is_locked(minigame_id):
		return false
	for building: Dictionary in get_hosts(minigame_id, Vector3.ZERO):
		if _city_map.is_connected_to_road(building):
			return true
	return false


## True if [param minigame_id] needs the full game the player hasn't unlocked.
static func is_locked(minigame_id: String) -> bool:
	return bool(GameData.get_minigame(minigame_id).get("requires_full_game", false)) and not GameState.full_game_unlocked


func _entry_for(minigame: Dictionary) -> Dictionary:
	var id: String = String(minigame.get("id", ""))
	var host_id: String = String(minigame.get("host_building", ""))
	var host_name: String = String(GameData.get_building(host_id).get("name", host_id))
	var hosts: Array[Dictionary] = get_hosts(id, Vector3.ZERO)
	var entry: Dictionary = {
		"id": id, "title": String(minigame.get("title", id)), "host_id": host_id, "host_name": host_name,
		"host_count": hosts.size(), "go_text": GO_MANY_TEXT % hosts.size() if hosts.size() > 1 else GO_TEXT,
		"icon_state": MinigameIcon.State.PLAYABLE, "action": Action.NONE, "action_text": "", "action_enabled": false,
	}
	if is_locked(id):
		entry["status"] = STATUS_FULL_GAME
		entry["icon_state"] = MinigameIcon.State.LOCKED
	elif not hosts.is_empty():
		_describe_placed(entry, hosts)
	else:
		_describe_unbuilt(entry)
	return entry


func _describe_placed(entry: Dictionary, hosts: Array[Dictionary]) -> void:
	entry["action"] = Action.PLAY
	entry["action_text"] = PLAY_TEXT
	if can_play(String(entry["id"])):
		entry["action_enabled"] = true
		entry["status"] = STATUS_PLAY_MANY % hosts.size() if hosts.size() > 1 else STATUS_PLAY % entry["host_name"]
	else:
		entry["status"] = STATUS_NEEDS_ROAD % entry["host_name"]
		entry["icon_state"] = MinigameIcon.State.WARNING


func _describe_unbuilt(entry: Dictionary) -> void:
	var host_id: String = String(entry["host_id"])
	entry["action"] = Action.BUILD
	entry["action_text"] = BUILD_TEXT
	if not _city_map.is_buildable(host_id) or GameData.get_building(host_id).is_empty():
		entry["action"] = Action.NONE
		entry["status"] = STATUS_BUILD % entry["host_name"]
	elif not _city_map.is_unlocked(host_id):
		entry["status"] = STATUS_BUILD_LOCKED % [entry["host_name"], _city_map.get_unlock_level(host_id)]
	elif not Economy.can_afford(_city_map.get_cost(host_id)):
		entry["status"] = STATUS_BUILD_COST % [entry["host_name"], _describe_cost(_city_map.get_cost(host_id))]
	else:
		entry["status"] = STATUS_BUILD % entry["host_name"]
		entry["action_enabled"] = true


## "120 coins, 6 materials".
static func _describe_cost(cost: Dictionary) -> String:
	var parts: PackedStringArray = []
	for resource_id: Variant in cost:
		var resource_name: String = String(GameData.get_resource_definition(String(resource_id)).get("name", resource_id))
		parts.append(COST_ENTRY % [int(cost[resource_id]), resource_name.to_lower()])
	return ", ".join(parts)
