## The rules of a growing household (node-free): how good life is (the
## life-quality multiplier relationships grow by), which requirements a
## step needs and what to do about each, how many beds the home has, and
## who can adopt or welcome a baby.
##
## Everything tunable is in data/family.json ("growth", "children",
## "sleeping_places", "household"). Requirement keys, shared with
## relationship stage gates ([RelationshipRules]):
## - [code]happiness[/code]: the acting resident's happiness % at least this
## - [code]home_comfort[/code]: average home comfort rating 0..1 at least this
## - [code]social_places[/code]: road-connected places to meet at least this
## - [code]spare_bed[/code]: the beds sleep at least one more than live at home
## - [code]household_space[/code]: fewer residents than the household cap
## - [code]friends[/code]: friends (or closer) the acting resident has
## Each unmet one becomes a short, concrete step ("Raise home comfort to
## Cosy") so the UI can always say what to do next.
class_name HouseholdRules
extends RefCounted

## Routes to a new child.
const ROUTE_ADOPT: String = "adopt"
const ROUTE_BABY: String = "baby"

## Requirement keys.
const REQ_HAPPINESS: String = "happiness"
const REQ_HOME_COMFORT: String = "home_comfort"
const REQ_SOCIAL_PLACES: String = "social_places"
const REQ_SPARE_BED: String = "spare_bed"
const REQ_HOUSEHOLD_SPACE: String = "household_space"
const REQ_FRIENDS: String = "friends"

## Fallbacks when data lacks a value.
const DEFAULT_CAP: int = 6
const DEFAULT_MIN_MULTIPLIER: float = 0.5
const DEFAULT_MAX_MULTIPLIER: float = 1.5

## Short steps for unmet requirements (fields: {name}/{their}... of the
## acting resident, {target}, {value}, {label}, {cap}).
const STEP_HAPPINESS: String = "Raise {name}'s happiness to {target}%"
const STEP_HOME_COMFORT: String = "Raise home comfort to {label}"
const STEP_SOCIAL_PLACES: String = "Build another place to meet - a park or community hall"
const STEP_SPARE_BED: String = "Add another bed at home"
const STEP_HOUSEHOLD_SPACE: String = "Make room at home (it holds {cap})"
const STEP_FRIENDS: String = "Help {name} make a friend first"

## Longer explanations for the same requirements (cards, child panel).
const DETAIL_HAPPINESS: String = "{name}'s happiness: {value}% of {target}% - meet {their} needs"
const DETAIL_HOME_COMFORT: String = "Home comfort: {current} - needs {label} (decorate the home)"
const DETAIL_SOCIAL_PLACES: String = "Places to meet in town: {value} of {target}"
const DETAIL_SPARE_BED: String = "Beds sleep {value} - needs {target} (Decorate > Beds)"
const DETAIL_HOUSEHOLD_SPACE: String = "The home holds {cap} residents - it's full"
const DETAIL_FRIENDS: String = "Friends to lean on: {value} of {target}"

## Household cap (most residents at home).
## Tries at drawing a first name nobody around has yet.
const UNIQUE_NAME_ATTEMPTS: int = 12

var cap: int = DEFAULT_CAP

var _table: Dictionary = {}
var _growth: Dictionary = {}
var _children: Dictionary = {}
var _sleeping: Dictionary = {}
var _stages: LifeStages
var _relationship_rules: RelationshipRules
## Comfort rating labels, highest "min" first.
var _comfort_labels: Array[Dictionary] = []


## [param family_table] is data/family.json; [param comfort_labels] the
## rating labels of data/home.json "comfort" (for naming comfort targets).
func _init(family_table: Dictionary, comfort_labels: Array = []) -> void:
	_table = family_table
	_growth = family_table.get("growth", {})
	_children = family_table.get("children", {})
	_sleeping = family_table.get("sleeping_places", {})
	cap = int(Dictionary(family_table.get("household", {})).get("cap", DEFAULT_CAP))
	_stages = LifeStages.new(family_table)
	_relationship_rules = RelationshipRules.new(family_table)
	for entry: Variant in comfort_labels:
		if entry is Dictionary:
			_comfort_labels.append(entry)
	_comfort_labels.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.get("min", 0.0)) > float(b.get("min", 0.0)))


# --- Life quality --------------------------------------------------------------------

## How fast relationships grow for someone with [param happiness] in
## [param context]: from data "growth" min_multiplier (life is hard) to
## max_multiplier (happy, cosy home, lively town).
func quality_multiplier(happiness: float, context: LifeContext) -> float:
	var low: float = float(_growth.get("happiness_low", 40.0))
	var high: float = float(_growth.get("happiness_high", 85.0))
	var happy_share: float = clampf(inverse_lerp(low, high, happiness), 0.0, 1.0) if high > low else 1.0
	var amenities_full: float = maxf(1.0, float(_growth.get("amenities_full", 4.0)))
	var amenity_share: float = clampf(float(context.social_places) / amenities_full, 0.0, 1.0)
	var quality: float = float(_growth.get("happiness_weight", 0.4)) * happy_share \
		+ float(_growth.get("comfort_weight", 0.3)) * clampf(context.home_comfort, 0.0, 1.0) \
		+ float(_growth.get("amenities_weight", 0.3)) * amenity_share
	var lowest: float = float(_growth.get("min_multiplier", DEFAULT_MIN_MULTIPLIER))
	var highest: float = float(_growth.get("max_multiplier", DEFAULT_MAX_MULTIPLIER))
	return lerpf(lowest, highest, clampf(quality, 0.0, 1.0))


## People the beds of [param item_ids] (furniture ids at home) sleep.
func count_sleeping_places(item_ids: Array[String]) -> int:
	var places: int = 0
	for item_id: String in item_ids:
		places += int(_sleeping.get(item_id, 0))
	return places


## The comfort rating word for a 0..1 score ("Cosy").
func comfort_label(score: float) -> String:
	for entry: Dictionary in _comfort_labels:
		if score >= float(entry.get("min", 0.0)):
			return String(entry.get("name", ""))
	return ""


## True if another resident may join a household of [param size].
func has_space(size: int) -> bool:
	return size < cap


# --- Requirements --------------------------------------------------------------------

## The requirements in [param requires] that [param resident] (the one
## acting) does not meet: [code][{"key", "step", "detail"}][/code] in data
## order, [] when everything is fine. [param joining] residents would join
## the household (beds and space are checked for them).
func missing_requirements(requires: Dictionary, resident: Resident, household: Household, context: LifeContext, joining: int = 1) -> Array[Dictionary]:
	var missing: Array[Dictionary] = []
	for key: Variant in requires:
		var wanted: Variant = requires[key]
		var fields: Dictionary = {}
		var met: bool = true
		match String(key):
			REQ_HAPPINESS:
				var value: float = context.get_happiness(resident.id)
				met = value >= float(wanted)
				fields = {"target": roundi(float(wanted)), "value": roundi(value)}
			REQ_HOME_COMFORT:
				met = context.home_comfort >= float(wanted)
				fields = {"label": comfort_label(float(wanted)), "current": comfort_label(context.home_comfort)}
			REQ_SOCIAL_PLACES:
				met = context.social_places >= int(wanted)
				fields = {"target": int(wanted), "value": context.social_places}
			REQ_SPARE_BED:
				var needed: int = household.members.size() + joining
				met = not bool(wanted) or context.sleeping_places >= needed
				fields = {"target": needed, "value": context.sleeping_places}
			REQ_HOUSEHOLD_SPACE:
				met = not bool(wanted) or household.members.size() + joining <= cap
				fields = {"cap": cap}
			REQ_FRIENDS:
				var friends: int = count_friends(resident, household)
				met = friends >= int(wanted)
				fields = {"target": int(wanted), "value": friends}
		if not met:
			missing.append({
				"key": String(key),
				"step": resident.fill_text(_step_text(String(key)), null, fields),
				"detail": resident.fill_text(_detail_text(String(key)), null, fields),
			})
	return missing


## How many friends (or closer) [param resident] has among living people.
func count_friends(resident: Resident, household: Household) -> int:
	var count: int = 0
	var friend_index: int = _relationship_rules.get_stage_index(_relationship_rules.friend_stage)
	var mine: Dictionary = household.get_relationships_of(resident.id)
	for other_id: Variant in mine:
		if household.get_person(String(other_id)) != null \
				and _relationship_rules.get_stage_index(String(Dictionary(mine[other_id]).get("stage", ""))) >= friend_index:
			count += 1
	return count


# --- Children ------------------------------------------------------------------------

## The member [param parent] could raise a child with: their partner
## living at home at the couple stage or beyond (null when single).
func get_co_parent(parent: Resident, household: Household) -> Resident:
	var couple_stage: String = String(_children.get("couple_stage", "living_together"))
	var partner_id: String = household.get_partner_id(parent.id, _relationship_rules.get_stage_ids(), couple_stage)
	return household.get_member(partner_id)


## Whether [param parent] can welcome a child by [param route] (ROUTE_ADOPT
## for anyone; ROUTE_BABY for couples only):
## [code]{"ok": bool, "missing": [{"key", "step", "detail"}], "co_parent": Resident or null, "cost": Dictionary}[/code].
## "missing" also lists "adult" / "couple" when the route doesn't apply.
## Money is not checked here (Economy does that when it is spent).
func get_child_status(parent: Resident, household: Household, context: LifeContext, route: String) -> Dictionary:
	var co_parent: Resident = get_co_parent(parent, household) if parent != null else null
	var missing: Array[Dictionary] = []
	if parent == null or not _stages.is_adult_stage(parent.stage):
		missing.append({"key": "adult", "step": "Only grown-ups can raise a child", "detail": "Only grown-ups can raise a child"})
	elif route == ROUTE_BABY and co_parent == null:
		missing.append({"key": "couple", "step": "A baby needs a couple living together - adoption is open to everyone",
			"detail": "A baby needs a couple living together - adoption is open to everyone"})
	else:
		missing = missing_requirements(_children.get("requires", {}), parent, household, context)
		if co_parent == null:
			missing.append_array(missing_requirements(_children.get("single_parent_requires", {}), parent, household, context))
	return {"ok": missing.is_empty(), "missing": missing, "co_parent": co_parent, "cost": get_child_cost()}


## What welcoming a child costs (spent through Economy).
func get_child_cost() -> Dictionary:
	return Dictionary(_children.get("cost", {})).duplicate()


## Stage a new child starts at (an adopted child is sometimes a teen:
## pass a 0..1 [param roll] so callers control the randomness).
func get_child_start_stage(route: String, roll: float) -> String:
	if route == ROUTE_ADOPT and roll < float(_children.get("adopt_teen_chance", 0.0)):
		return _stages.get_next_stage(String(_children.get("start_stage", "child")))
	return String(_children.get("start_stage", "child"))


# --- Neighbours ----------------------------------------------------------------------

## How many named neighbours a town with [param social_places] places to
## meet should have (data "neighbours": base_count + per_social_place each,
## at most max).
func get_neighbour_target(social_places: int) -> int:
	var settings: Dictionary = _table.get("neighbours", {})
	var target: int = int(settings.get("base_count", 3)) + int(settings.get("per_social_place", 1)) * social_places
	return mini(target, int(settings.get("max", target)))


## Fills the town up to [method get_neighbour_target] with new neighbours
## from [param generator], and makes sure every single grown-up at home has
## at least data "min_compatible" neighbours they could date (adding a
## couple beyond the cap if needed). Returns the neighbours added.
func top_up_neighbours(household: Household, generator: ResidentGenerator, social_places: int) -> Array[Resident]:
	var added: Array[Resident] = []
	var settings: Dictionary = _table.get("neighbours", {})
	for adult: Resident in household.get_adults(_stages):
		if household.get_partner_id(adult.id, _relationship_rules.get_stage_ids(), _relationship_rules.dating_stage) != "":
			continue
		var needed: int = int(settings.get("min_compatible", 0)) - count_possible_partners(adult, household)
		for _missing: int in needed:
			var neighbour: Resident = generator.make_compatible_with(adult, household.make_id())
			give_unique_name(neighbour, household, generator)
			household.add_neighbour(neighbour)
			added.append(neighbour)
	var target: int = get_neighbour_target(social_places)
	while household.neighbours.size() < target:
		var neighbour: Resident = generator.make_neighbour(household.make_id())
		give_unique_name(neighbour, household, generator)
		household.add_neighbour(neighbour)
		added.append(neighbour)
	return added


## Re-rolls [param resident]'s first name (a few tries) while someone at
## home or in town already has it, so two "Ayo"s never meet.
func give_unique_name(resident: Resident, household: Household, generator: ResidentGenerator) -> void:
	for _attempt: int in UNIQUE_NAME_ATTEMPTS:
		if not is_name_taken(resident.first_name, household):
			return
		resident.first_name = generator.random_first_name(resident.gender)


## True if anyone at home or in town is called [param first_name].
static func is_name_taken(first_name: String, household: Household) -> bool:
	for person: Resident in household.members + household.neighbours:
		if person.first_name == first_name:
			return true
	return false


## Neighbours [param adult] could still date (mutually attracted, free).
func count_possible_partners(adult: Resident, household: Household) -> int:
	var count: int = 0
	for neighbour: Resident in household.neighbours:
		if _relationship_rules.get_romance_block(adult, neighbour, household) == RelationshipRules.BLOCK_NONE:
			count += 1
	return count


func _step_text(key: String) -> String:
	match key:
		REQ_HAPPINESS: return STEP_HAPPINESS
		REQ_HOME_COMFORT: return STEP_HOME_COMFORT
		REQ_SOCIAL_PLACES: return STEP_SOCIAL_PLACES
		REQ_SPARE_BED: return STEP_SPARE_BED
		REQ_HOUSEHOLD_SPACE: return STEP_HOUSEHOLD_SPACE
		REQ_FRIENDS: return STEP_FRIENDS
	return key


func _detail_text(key: String) -> String:
	match key:
		REQ_HAPPINESS: return DETAIL_HAPPINESS
		REQ_HOME_COMFORT: return DETAIL_HOME_COMFORT
		REQ_SOCIAL_PLACES: return DETAIL_SOCIAL_PLACES
		REQ_SPARE_BED: return DETAIL_SPARE_BED
		REQ_HOUSEHOLD_SPACE: return DETAIL_HOUSEHOLD_SPACE
		REQ_FRIENDS: return DETAIL_FRIENDS
	return key
