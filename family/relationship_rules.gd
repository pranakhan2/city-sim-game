## How relationships grow (node-free): the stages from stranger to married,
## points, who can date whom, the player's interaction choices and - most
## importantly for the UI - what the next concrete step is.
##
## Built from data/family.json "relationships". A relationship is a plain
## record in [Household] ({"stage", "points", "met_at"}). Points come from
## shared time and interactions, always multiplied by the life-quality
## multiplier ([method HouseholdRules.quality_multiplier]), so improving a
## resident's life is the path to romance. Friendship stages advance on
## their own when their points are full; romantic steps are the player's
## choice (an action button) once points are full and the stage's
## requirements are met.
##
## Romance needs mutual attraction ([method are_mutually_attracted],
## checked both ways), both grown-ups, and neither already with someone
## else. Anyone else simply stays a friend - which is lovely too, and the
## texts say so kindly.
class_name RelationshipRules
extends RefCounted

## What [method get_status] says about a pair.
const STATE_NOT_MET: String = "not_met"
const STATE_GROWING: String = "growing"
const STATE_READY: String = "ready"
const STATE_BLOCKED: String = "blocked"
const STATE_FRIENDS: String = "friends"
const STATE_COMPLETE: String = "complete"

## Why romance is not possible (see [method get_romance_block]).
const BLOCK_NONE: String = ""
const BLOCK_NOT_ADULT: String = "not_adult"
const BLOCK_NOT_ATTRACTED: String = "not_attracted"
const BLOCK_TAKEN: String = "taken"
const BLOCK_OTHER_TAKEN: String = "other_taken"
const BLOCK_FAMILY: String = "family"

## Hints (fields: the acting resident as {name}/{they}..., the other
## person as {other_name}/{other_they}..., {place}, {step}, {action}).
const HINT_NOT_MET: String = "Say hello to {other_name} - {other_they} often visit{other_s} the {place}"
const HINT_NOT_MET_NO_PLACE: String = "Say hello to {other_name}"
const HINT_GROWING: String = "{name} would love to see {other_name} again - chat, share a gift or visit the {place} together"
const HINT_GROWING_NO_PLACE: String = "{name} would love to see {other_name} again - chat or share a gift"
const HINT_READY: String = "{action} - open {other_name}'s card"
const HINT_BLOCKED: String = "{step} to {action_lower}"
const HINT_FRIENDS: String = "{other_name} and {name} are dear friends"
const HINT_TAKEN: String = "{name} is with someone - {other_name} is a treasured friend"
const HINT_OTHER_TAKEN: String = "{other_name} is with someone - {other_they} {is} a treasured friend"
const HINT_NOT_ADULT: String = "{other_name} and {name} are friends"
const HINT_COMPLETE: String = "{name} and {other_name} are married"
const DEFAULT_PLACE: String = "café"

## Stage ids from data (defaults match the shipped file).
var friend_stage: String = "friend"
var partner_stage: String = "partner"
var living_together_stage: String = "living_together"
var married_stage: String = "married"
## Earliest stage that is romantic (the "next" of the first romantic stage).
var dating_stage: String = "dating"

var _stages: Array[Dictionary] = []
var _by_id: Dictionary = {}
var _interactions: Array[Dictionary] = []
var _table: Dictionary = {}
var _life: LifeStages


## [param family_table] is data/family.json.
func _init(family_table: Dictionary) -> void:
	_table = family_table.get("relationships", {})
	_life = LifeStages.new(family_table)
	for entry: Variant in _table.get("stages", []):
		if entry is Dictionary:
			_stages.append(entry)
			_by_id[String(entry.get("id", ""))] = entry
	for entry: Variant in _table.get("interactions", []):
		if entry is Dictionary:
			_interactions.append(entry)
	friend_stage = String(_table.get("friend_stage", friend_stage))
	partner_stage = String(_table.get("partner_stage", partner_stage))
	living_together_stage = String(_table.get("living_together_stage", living_together_stage))
	married_stage = String(_table.get("married_stage", married_stage))
	dating_stage = String(Dictionary(_by_id.get(friend_stage, {})).get("next", dating_stage))


# --- Stages --------------------------------------------------------------------------

## Stage ids in order.
func get_stage_ids() -> Array[String]:
	var ids: Array[String] = []
	for stage: Dictionary in _stages:
		ids.append(String(stage.get("id", "")))
	return ids


## 0-based index of [param stage_id] (-1 if unknown).
func get_stage_index(stage_id: String) -> int:
	return get_stage_ids().find(stage_id)


## Player-facing stage name ("Friend").
func get_stage_name(stage_id: String) -> String:
	return String(Dictionary(_by_id.get(stage_id, {})).get("name", stage_id.capitalize()))


## The data entry for [param stage_id] ({} if unknown).
func get_stage(stage_id: String) -> Dictionary:
	return _by_id.get(stage_id, {})


## Points needed to finish [param stage_id] (0 = nothing more to earn).
func get_points_needed(stage_id: String) -> float:
	return float(get_stage(stage_id).get("points", 0.0))


## True once the pair is at least [param stage_id].
func is_at_least(record: Dictionary, stage_id: String) -> bool:
	return get_stage_index(String(record.get("stage", Household.STRANGER))) >= get_stage_index(stage_id)


## Points given when two people meet.
func get_meet_points() -> float:
	return float(_table.get("meet_points", 0.0))


## Points per minute two people earn while at the same place.
func get_shared_points_per_minute() -> float:
	return float(_table.get("shared_points_per_minute", 0.0))


# --- Who can date whom ---------------------------------------------------------------

## True when each is attracted to the other's gender (checked both ways).
static func are_mutually_attracted(a: Resident, b: Resident) -> bool:
	return a.is_attracted_to(b.gender) and b.is_attracted_to(a.gender)


## Why [param a] and [param b] cannot be romantic ([constant BLOCK_NONE]
## when they can): not grown-ups, not mutually attracted, related, or one
## of them already with someone else.
func get_romance_block(a: Resident, b: Resident, household: Household) -> String:
	if not _life.is_adult_stage(a.stage) or not _life.is_adult_stage(b.stage):
		return BLOCK_NOT_ADULT
	if a.parent_ids.has(b.id) or b.parent_ids.has(a.id) or _share_a_parent(a, b):
		return BLOCK_FAMILY
	if not are_mutually_attracted(a, b):
		return BLOCK_NOT_ATTRACTED
	var a_partner: String = household.get_partner_id(a.id, get_stage_ids(), dating_stage)
	if not a_partner.is_empty() and a_partner != b.id:
		return BLOCK_TAKEN
	var b_partner: String = household.get_partner_id(b.id, get_stage_ids(), dating_stage)
	if not b_partner.is_empty() and b_partner != a.id:
		return BLOCK_OTHER_TAKEN
	return BLOCK_NONE


# --- Changing a relationship -----------------------------------------------------------

## They meet: a stranger record becomes an acquaintance with the meet
## points. Returns false if they had already met.
func meet(record: Dictionary, play_seconds: float) -> bool:
	if String(record.get("stage", Household.STRANGER)) != Household.STRANGER:
		return false
	record["stage"] = String(get_stage(Household.STRANGER).get("next", "acquaintance"))
	record["points"] = get_meet_points()
	record["met_at"] = play_seconds
	return true


## Adds [param amount] points (already multiplied by life quality), capped
## at what the stage needs. Friendship stages marked "auto" move on by
## themselves: returns the new stage id when that happened, else "".
## Strangers must [method meet] first (nothing happens).
func add_points(record: Dictionary, amount: float) -> String:
	var stage_id: String = String(record.get("stage", Household.STRANGER))
	if stage_id == Household.STRANGER or amount <= 0.0:
		return ""
	var needed: float = get_points_needed(stage_id)
	record["points"] = minf(needed, float(record.get("points", 0.0)) + amount)
	var stage: Dictionary = get_stage(stage_id)
	if bool(stage.get("auto", false)) and needed > 0.0 and float(record["points"]) >= needed and stage.has("next"):
		record["stage"] = String(stage["next"])
		record["points"] = 0.0
		return String(stage["next"])
	return ""


## Moves the pair on to the next stage (the player's action). Returns the
## new stage id ("" if there is none).
func take_step(record: Dictionary) -> String:
	var next: String = String(get_stage(String(record.get("stage", ""))).get("next", ""))
	if next.is_empty():
		return ""
	record["stage"] = next
	record["points"] = 0.0
	return next


## Sets the pair straight to [param stage_id] with [param points] (debug).
func set_stage(record: Dictionary, stage_id: String, points: float = 0.0) -> void:
	if _by_id.has(stage_id):
		record["stage"] = stage_id
		record["points"] = clampf(points, 0.0, get_points_needed(stage_id))
		if float(record.get("met_at", -1.0)) < 0.0:
			record["met_at"] = 0.0


# --- Interactions --------------------------------------------------------------------

## Every interaction from data (id, name, points, cooldown_seconds, cost,
## min_stage, restores).
func get_interactions() -> Array[Dictionary]:
	return _interactions


## The interaction with [param interaction_id] ({} if unknown).
func get_interaction(interaction_id: String) -> Dictionary:
	for interaction: Dictionary in _interactions:
		if String(interaction.get("id", "")) == interaction_id:
			return interaction
	return {}


## True if [param interaction] is offered at the pair's stage.
func is_interaction_offered(interaction: Dictionary, record: Dictionary) -> bool:
	return is_at_least(record, String(interaction.get("min_stage", Household.STRANGER))) \
		and String(record.get("stage", Household.STRANGER)) != Household.STRANGER


# --- What next? ----------------------------------------------------------------------

## Everything the UI needs about [param actor] (a household grown-up) and
## [param other]:
## [codeblock]
## {"stage", "stage_name", "points", "needed", "progress" (0..1),
##  "state" (STATE_*), "action" ("Ask Sam on a date" when READY or BLOCKED),
##  "missing" (unmet requirements, see HouseholdRules), "hint" (one
##  concrete next step for the player), "romance_block" (BLOCK_*)}
## [/codeblock]
func get_status(actor: Resident, other: Resident, household: Household, context: LifeContext, rules: HouseholdRules) -> Dictionary:
	var record: Dictionary = household.get_relationship(actor.id, other.id)
	var stage_id: String = String(record.get("stage", Household.STRANGER))
	var stage: Dictionary = get_stage(stage_id)
	var needed: float = get_points_needed(stage_id)
	var points: float = float(record.get("points", 0.0))
	var place: String = context.meeting_place_name.to_lower() if not context.meeting_place_name.is_empty() else ""
	var status: Dictionary = {
		"stage": stage_id,
		"stage_name": get_stage_name(stage_id),
		"points": points,
		"needed": needed,
		"progress": clampf(points / needed, 0.0, 1.0) if needed > 0.0 else 1.0,
		"state": STATE_GROWING,
		"action": "",
		"missing": [],
		"hint": "",
		"romance_block": get_romance_block(actor, other, household),
	}
	var fields: Dictionary = {"place": place if not place.is_empty() else DEFAULT_PLACE}
	if stage_id == Household.STRANGER:
		status["state"] = STATE_NOT_MET
		status["hint"] = actor.fill_text(HINT_NOT_MET if not place.is_empty() else HINT_NOT_MET_NO_PLACE, other, fields)
		return status
	if not stage.has("next"):
		status["state"] = STATE_COMPLETE
		status["hint"] = actor.fill_text(HINT_COMPLETE, other)
		return status
	if bool(stage.get("romantic", false)) and status["romance_block"] != BLOCK_NONE:
		status["state"] = STATE_FRIENDS
		status["hint"] = actor.fill_text(_friends_hint(String(status["romance_block"])), other)
		return status
	if points < needed:
		status["hint"] = actor.fill_text(HINT_GROWING if not place.is_empty() else HINT_GROWING_NO_PLACE, other, fields)
		return status
	var action: String = actor.fill_text(String(stage.get("action", "")), other)
	status["action"] = action
	var joining: int = 1 if String(stage.get("next", "")) == living_together_stage else 0
	var requires: Dictionary = stage.get("requires", {})
	if joining == 0:
		# Space and beds only matter when someone moves in.
		requires = requires.duplicate()
		requires.erase(HouseholdRules.REQ_SPARE_BED)
		requires.erase(HouseholdRules.REQ_HOUSEHOLD_SPACE)
	var missing: Array[Dictionary] = rules.missing_requirements(requires, actor, household, context, joining)
	status["missing"] = missing
	if missing.is_empty():
		status["state"] = STATE_READY
		status["hint"] = actor.fill_text(HINT_READY, other, {"action": action})
	else:
		status["state"] = STATE_BLOCKED
		status["hint"] = actor.fill_text(HINT_BLOCKED, other, {
			"step": String(missing[0]["step"]),
			"action_lower": action.substr(0, 1).to_lower() + action.substr(1),
		})
	return status


func _friends_hint(block: String) -> String:
	match block:
		BLOCK_TAKEN:
			return HINT_TAKEN
		BLOCK_OTHER_TAKEN:
			return HINT_OTHER_TAKEN
		BLOCK_NOT_ADULT, BLOCK_FAMILY:
			return HINT_NOT_ADULT
	return HINT_FRIENDS


func _share_a_parent(a: Resident, b: Resident) -> bool:
	for parent_id: String in a.parent_ids:
		if b.parent_ids.has(parent_id):
			return true
	return false
