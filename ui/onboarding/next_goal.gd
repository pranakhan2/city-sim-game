## Works out the one-line "next goal" suggestion shown on the city screen
## once the first-time guide is over, so the player always has a direction.
##
## Node-free: reads [CityMap] (what stands, what is served, what is
## connected), GameState (family needs, level, resources) and GameData.
## Suggestions are tried in order and the first that applies wins:
## 1. a need nothing in town serves well, named after the member who is
##    lowest on it ("Pip wants some fun - build something for Fun");
## 2. a building that is not connected to a road;
## 2b. the household's own next step (meet someone, ask on a date, grow
##    the family...), given by the city's [FamilyController];
## 3. a new building type the player can afford right now;
## 4. the next level's unlock ("Reach level 3 to unlock the Market Hall");
## 5. saving up for a building not built yet;
## 6. the free version's level cap;
## 7. decorating the home.
## Texts and the "served well" threshold live in data/onboarding.json.
class_name NextGoal
extends RefCounted

## Catalogue categories never suggested as "build a ..." goals (roads are
## covered by goal 2, decorations are optional).
const SKIPPED_CATEGORIES: PackedStringArray = ["road", "decor"]

## Fallback when the data file has no threshold.
const DEFAULT_WELL_SERVED_AMOUNT: int = 20


## The suggestion for the city shown by [param city_map] ("" if none
## applies). [param family_goal] is the household's own next step ("" if none).
static func suggest(city_map: CityMap, family_goal: String = "") -> String:
	var texts: Dictionary = GameData.get_table(OnboardingHint.ONBOARDING_TABLE).get("next_goals", {})
	var suggestion: String = _unserved_need(city_map, texts)
	if suggestion.is_empty():
		suggestion = _disconnected_building(city_map, texts)
	if suggestion.is_empty():
		suggestion = family_goal
	if suggestion.is_empty():
		suggestion = _affordable_building(city_map, texts)
	if suggestion.is_empty():
		suggestion = _next_unlock(texts)
	if suggestion.is_empty():
		suggestion = _save_up(city_map, texts)
	if suggestion.is_empty() and GameState.is_at_free_level_cap():
		suggestion = String(texts.get("free_cap", "")).format({"level": GameData.get_free_level_cap() + 1})
	if suggestion.is_empty():
		suggestion = String(texts.get("decorate", ""))
	return suggestion


# --- The individual goals ----------------------------------------------------

static func _unserved_need(city_map: CityMap, texts: Dictionary) -> String:
	var rules: Dictionary = GameData.get_table(OnboardingHint.ONBOARDING_TABLE).get("next_goal_rules", {})
	var well_served: int = int(rules.get("well_served_amount", DEFAULT_WELL_SERVED_AMOUNT))
	var best_value: float = INF
	var best_member: Dictionary = {}
	var best_need: Dictionary = {}
	for need: Variant in GameData.get_table("needs").get("needs", []):
		if not (need is Dictionary) or _best_serve(city_map, String(need.get("id", ""))) >= well_served:
			continue
		for member: Dictionary in GameState.family:
			var value: float = float(Dictionary(member.get("needs", {})).get(need.get("id", ""), 100.0))
			if value < best_value:
				best_value = value
				best_member = member
				best_need = need
	if best_need.is_empty():
		return ""
	return String(texts.get("unserved_need", "")).format({
		"name": String(best_member.get("name", "")),
		"want": String(best_need.get("want_text", "")),
		"need": String(best_need.get("name", "")),
	})


## Biggest per-visit restore of [param need] among road-connected buildings.
static func _best_serve(city_map: CityMap, need: String) -> int:
	var best: int = 0
	for building: Variant in city_map.get_buildings_serving(need):
		best = maxi(best, int(city_map.get_serves(building).get(need, 0)))
	return best


static func _disconnected_building(city_map: CityMap, texts: Dictionary) -> String:
	for building: Dictionary in city_map.get_buildings():
		var definition: Dictionary = city_map.get_definition(building)
		if bool(definition.get("requires_road", false)) and not city_map.is_connected_to_road(building):
			return String(texts.get("no_road", "")).format({"building": String(definition.get("name", ""))})
	return ""


static func _affordable_building(city_map: CityMap, texts: Dictionary) -> String:
	for definition: Dictionary in _unbuilt_unlocked(city_map):
		if Economy.can_afford(city_map.get_cost(String(definition.get("id", "")))):
			return String(texts.get("build_affordable", "")).format({"building": String(definition.get("name", ""))})
	return ""


static func _save_up(city_map: CityMap, texts: Dictionary) -> String:
	var candidates: Array[Dictionary] = _unbuilt_unlocked(city_map)
	if candidates.is_empty():
		return ""
	return String(texts.get("save_up", "")).format({"building": String(candidates[0].get("name", ""))})


static func _next_unlock(texts: Dictionary) -> String:
	var max_level: int = GameData.get_max_level() if GameState.full_game_unlocked else GameData.get_free_level_cap()
	for level: int in range(GameState.city_level + 1, max_level + 1):
		for definition: Dictionary in GameData.get_buildings():
			if int(definition.get("unlock_level", 1)) == level and _is_worth_suggesting(definition):
				return String(texts.get("next_unlock", "")).format({"level": level, "building": String(definition.get("name", ""))})
	return ""


# --- Helpers -----------------------------------------------------------------

## Unlocked catalogue buildings with none standing yet, in data order.
static func _unbuilt_unlocked(city_map: CityMap) -> Array[Dictionary]:
	var built: Dictionary = {}
	for building: Dictionary in city_map.get_buildings():
		built[building["id"]] = true
	var result: Array[Dictionary] = []
	for definition: Dictionary in GameData.get_buildings():
		var building_id: String = String(definition.get("id", ""))
		if not built.has(building_id) and city_map.is_buildable(building_id) \
				and city_map.is_unlocked(building_id) and _is_worth_suggesting(definition):
			result.append(definition)
	return result


## Skips roads, decorations, unbuildable entries and buildings that would do
## nothing for this player (serve no need and host a locked mini-game).
static func _is_worth_suggesting(definition: Dictionary) -> bool:
	if String(definition.get("category", "")) in SKIPPED_CATEGORIES or not bool(definition.get("buildable", true)):
		return false
	if not Dictionary(definition.get("serves", {})).is_empty():
		return true
	var minigame: Dictionary = GameData.get_minigame(String(definition.get("hosted_minigame", "")))
	return not minigame.is_empty() and (GameState.full_game_unlocked or not bool(minigame.get("requires_full_game", false)))
