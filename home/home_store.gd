## The home system's link to the game's data and save (static helpers).
##
## [HomeLayout] and [HomeComfort] are pure rules; this class feeds them
## from the autoloads: data/home.json, data/furniture.json, data/needs.json
## and the "home" section of GameState system data. It is also the public
## API other systems use, e.g. the city asks [method get_home_serves] what
## the family house restores, so the house reflects its furniture without
## the city knowing anything about furniture.
##
## Saved section [code]GameState.get_system_data("home")[/code]:
## [code]{"furniture": [{"id", "cell": [x, y], "rotation"}]}[/code]. A save
## without it (new game, or a save from before homes existed) reads as the
## starter set; nothing is written until the player changes the room.
class_name HomeStore
extends RefCounted

## Key of the saved section in GameState system data.
const SYSTEM_KEY: String = "home"

## Data tables (data/<name>.json).
const HOME_TABLE: String = "home"
const FURNITURE_TABLE: String = "furniture"

## Used when data/home.json lacks a value.
const DEFAULT_ROOM_SIZE: Vector2i = Vector2i(8, 6)
const DEFAULT_CELL_SIZE: float = 1.0
const DEFAULT_REFUND_RATIO: float = 0.5

## Refusals for buying furniture.
const REASON_LOCKED: String = "Unlocks at level %d"
const REASON_CANNOT_AFFORD: String = "Not enough %s"


# --- Data ------------------------------------------------------------------------------

## data/home.json (read-only).
static func get_home_table() -> Dictionary:
	return GameData.get_table(HOME_TABLE)


## Floor size of the room in cells.
static func get_room_size() -> Vector2i:
	var raw: Variant = get_home_table().get("room_size", [])
	if raw is Array and (raw as Array).size() >= 2:
		return Vector2i(int(raw[0]), int(raw[1]))
	return DEFAULT_ROOM_SIZE


## World units per floor cell.
static func get_cell_size() -> float:
	return float(get_home_table().get("cell_size", DEFAULT_CELL_SIZE))


## Furniture id -> definition, from data/furniture.json (read-only).
static func get_definitions() -> Dictionary:
	var by_id: Dictionary = {}
	for item: Variant in GameData.get_table(FURNITURE_TABLE).get("items", []):
		if item is Dictionary:
			by_id[String(item.get("id", ""))] = item
	return by_id


## The definition of one furniture item ({} if unknown).
static func get_definition(item_id: String) -> Dictionary:
	return get_definitions().get(item_id, {})


## Catalogue tabs: [{"id", "label"}] in display order.
static func get_categories() -> Array[Dictionary]:
	var categories: Array[Dictionary] = []
	for entry: Variant in GameData.get_table(FURNITURE_TABLE).get("categories", []):
		if entry is Dictionary:
			categories.append(entry)
	return categories


## Items in [param category], cheapest unlock level first (data order on ties).
static func get_catalogue(category: String) -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	for item: Variant in GameData.get_table(FURNITURE_TABLE).get("items", []):
		# Items with "catalogue": false (the keepsake) are given, never bought.
		if item is Dictionary and String(item.get("category", "")) == category and bool(item.get("catalogue", true)):
			items.append(item)
	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("unlock_level", 1)) < int(b.get("unlock_level", 1)))
	return items


## True once the city level reaches the item's unlock level (or the debug
## "unlock everything" cheat is on).
static func is_unlocked(item_id: String) -> bool:
	return DebugCheats.ignores_unlock_levels() or GameState.city_level >= int(get_definition(item_id).get("unlock_level", 1))


## Why the player can't buy [param item_id] right now ("" if they can).
static func get_buy_refusal(item_id: String) -> String:
	var definition: Dictionary = get_definition(item_id)
	if not is_unlocked(item_id):
		return REASON_LOCKED % int(definition.get("unlock_level", 1))
	var cost: Dictionary = definition.get("cost", {})
	# Economy decides affordability (it also knows about debug free costs).
	if Economy.can_afford(cost):
		return ""
	for resource_id: Variant in cost:
		if GameState.get_resource(String(resource_id)) < int(cost[resource_id]):
			return REASON_CANNOT_AFFORD % String(GameData.get_resource_definition(String(resource_id)).get("name", resource_id))
	return ""


## What selling [param item_id] gives back (its cost x refund_ratio, rounded down).
static func get_refund(item_id: String) -> Dictionary:
	var ratio: float = float(get_home_table().get("refund_ratio", DEFAULT_REFUND_RATIO))
	var refund: Dictionary = {}
	var cost: Dictionary = get_definition(item_id).get("cost", {})
	for resource_id: Variant in cost:
		var amount: int = floori(int(cost[resource_id]) * ratio)
		if amount > 0:
			refund[resource_id] = amount
	return refund


# --- Rules objects -----------------------------------------------------------------

## A [HomeComfort] built from the game data.
static func create_comfort() -> HomeComfort:
	return HomeComfort.new(get_home_table().get("comfort", {}), get_definitions(), NeedsLogic.from_game_data().get_need_ids())


## The saved layout (or the starter set if nothing is saved yet).
static func load_layout() -> HomeLayout:
	return HomeLayout.from_save_data(
		GameState.get_system_data(SYSTEM_KEY), get_room_size(), get_definitions(),
		get_home_table().get("starter_set", []))


## Writes [param layout] to GameState (which autosaves).
static func save_layout(layout: HomeLayout) -> void:
	var saved: Dictionary = GameState.get_system_data(SYSTEM_KEY)
	saved.merge(layout.to_save_data(), true)
	GameState.set_system_data(SYSTEM_KEY, saved)


## Public API for the city: what the family house restores per standard
## visit, need id -> points (same shape as a building's "serves").
static func get_home_serves() -> Dictionary:
	return create_comfort().compute_serves(load_layout().get_item_ids())


## Average comfort rating of the home, 0..1: every need's rating (what the
## house restores / its cap) averaged. The household rules use it ("raise
## home comfort to Cosy").
static func get_comfort_score() -> float:
	var comfort: HomeComfort = create_comfort()
	var ids: Array[String] = load_layout().get_item_ids()
	if comfort.need_ids.is_empty():
		return 0.0
	var total: float = 0.0
	for need: String in comfort.need_ids:
		total += comfort.get_rating(need, comfort.compute_need(ids, need))
	return total / float(comfort.need_ids.size())


## The comfort rating labels from data/home.json ([{"min", "name"}]).
static func get_comfort_labels() -> Array:
	return Dictionary(get_home_table().get("comfort", {})).get("rating_labels", [])


## Furniture ids placed at home now.
static func get_item_ids() -> Array[String]:
	return load_layout().get_item_ids()


## Places [param item_id] on the first free floor cell (a gift such as the
## keepsake). Returns false when the room has no space for it.
static func give_item(item_id: String) -> bool:
	var layout: HomeLayout = load_layout()
	for y: int in layout.size.y:
		for x: int in layout.size.x:
			var cell: Vector2i = Vector2i(x, y)
			if layout.check_placement(item_id, cell, 0).ok:
				layout.add(item_id, cell, 0)
				save_layout(layout)
				return true
	return false
