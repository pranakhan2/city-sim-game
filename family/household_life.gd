## The household's life story as one node-free service: time passing
## (ageing, a gentle passing, a newcomer when nobody is left), meeting
## people, relationships growing, milestones (moving in, marrying) and
## new children.
##
## Wraps a [Household] with its rules ([LifeStages], [RelationshipRules],
## [HouseholdRules]) and a [ResidentGenerator]. [FamilyController] (city),
## [HomeScene] and the debug tools all change the household through here,
## so the rules hold whoever asks, and the whole arc can be smoke-tested
## without a scene (tests/test_residents.gd). It never spends money: the
## caller asks [method get_interaction_refusal], spends through Economy,
## then calls [method apply_interaction].
##
## Every change returns "events" ([code][{"type": EVENT_*, ...}][/code])
## for the caller to show (moment cards, toasts, characters appearing).
class_name HouseholdLife
extends RefCounted

## Event types.
const EVENT_FIRST_RESIDENT: String = "first_resident"  ## {"resident_id"}: a brand-new game's resident.
const EVENT_NEWCOMER: String = "newcomer"  ## {"resident_id"}: someone new arrives after everyone has passed.
const EVENT_GREW_UP: String = "grew_up"  ## {"resident_id", "stage"}
const EVENT_PASSED: String = "passed"  ## {"resident_id", "memorial": history entry}
const EVENT_MET: String = "met"  ## {"resident_id", "other_id"}
const EVENT_STAGE: String = "stage"  ## {"resident_id", "other_id", "stage"}: a relationship moved on.
const EVENT_MOVED_IN: String = "moved_in"  ## {"resident_id", "other_id"}: other_id now lives at home.
const EVENT_MARRIED: String = "married"  ## {"resident_id", "other_id"}
const EVENT_CHILD: String = "child"  ## {"resident_id" (the child), "parent_ids", "route"}
const EVENT_MOVED_OUT: String = "moved_out"  ## {"resident_id"}

## Indoors the last stage stops this short of its end (see
## [method LifeStages.advance_without_passing]).
const INDOOR_AGE_CEILING: float = 0.999

## Refusals ([method get_interaction_refusal]).
const REFUSE_UNKNOWN: String = "That isn't possible right now"
const REFUSE_NOT_MET: String = "Say hello to {other_name} first"
const REFUSE_NOT_YET: String = "{name} and {other_name} aren't close enough for that yet"
const REFUSE_COOLDOWN: String = "{name} saw {other_name} only a moment ago - try again in %ds"
const REFUSE_NOT_ADULT: String = "Only grown-ups can do that"

## The household being lived in (read freely; change it through here).
var household: Household
var stages: LifeStages
var relationships: RelationshipRules
var rules: HouseholdRules
var generator: ResidentGenerator

var _logic: NeedsLogic
var _table: Dictionary = {}


## [param family_table] is data/family.json, [param comfort_labels] the
## rating labels of data/home.json "comfort". [param rng] may be seeded.
func _init(owned_household: Household, logic: NeedsLogic, family_table: Dictionary, comfort_labels: Array = [], rng: RandomNumberGenerator = null) -> void:
	household = owned_household
	_logic = logic
	_table = family_table
	stages = LifeStages.new(family_table)
	relationships = RelationshipRules.new(family_table)
	rules = HouseholdRules.new(family_table, comfort_labels)
	generator = ResidentGenerator.new(family_table, logic, rng)


# --- Time ----------------------------------------------------------------------------

## A brand-new game (nobody, no history) gets its first resident; a
## household that has lost everyone welcomes a newcomer. Otherwise nothing.
func ensure_someone_lives_here() -> Array[Dictionary]:
	if not household.is_empty():
		return []
	var newcomer: Resident = generator.make_newcomer(household.make_id())
	var first_ever: bool = household.history.is_empty()
	if first_ever:
		household.add_member(newcomer)
	else:
		household.welcome_newcomer(newcomer)
	var event_type: String = EVENT_FIRST_RESIDENT if first_ever else EVENT_NEWCOMER
	return [{"type": event_type, "resident_id": newcomer.id}]


## Lets [param seconds] of play pass: the play clock runs and every
## member ages by [param seconds] x [param aging_rate] (0 = ageing
## paused). With [param allow_passing] false (indoors) nobody completes
## their last stage. A passing is followed by a newcomer if nobody is left.
func advance_time(seconds: float, aging_rate: float, allow_passing: bool = true) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	household.play_seconds += seconds
	var aged: float = seconds * aging_rate
	if aged <= 0.0:
		return events
	var passing: Array[String] = []
	for member: Resident in household.members.duplicate():
		var result: String = stages.advance(member, aged) if allow_passing \
			else stages.advance_without_passing(member, aged, INDOOR_AGE_CEILING)
		if result == LifeStages.EVENT_GREW_UP:
			events.append({"type": EVENT_GREW_UP, "resident_id": member.id, "stage": member.stage})
		elif result == LifeStages.EVENT_PASSED:
			passing.append(member.id)
	for resident_id: String in passing:
		events.append_array(pass_away(resident_id))
	return events


## [param resident_id] passes away peacefully: a memorial joins the family
## history; if nobody is left a newcomer arrives. No penalties.
func pass_away(resident_id: String) -> Array[Dictionary]:
	var memorial: Dictionary = household.pass_away(resident_id, stages)
	if memorial.is_empty():
		return []
	var events: Array[Dictionary] = [{"type": EVENT_PASSED, "resident_id": resident_id, "memorial": memorial}]
	events.append_array(ensure_someone_lives_here())
	return events


# --- Meeting and growing closer ------------------------------------------------------

## The two meet (if they hadn't). Returns the events.
func meet(actor_id: String, other_id: String) -> Array[Dictionary]:
	var record: Dictionary = household.get_relationship(actor_id, other_id)
	if not relationships.meet(record, household.play_seconds):
		return []
	household.set_relationship(actor_id, other_id, record)
	return [{"type": EVENT_MET, "resident_id": actor_id, "other_id": other_id}]


## Time the two spent at the same place: they meet if they hadn't, then
## grow closer at data "shared_points_per_minute" x life quality.
func add_shared_time(actor_id: String, other_id: String, seconds: float, context: LifeContext, speed: float = 1.0) -> Array[Dictionary]:
	var events: Array[Dictionary] = meet(actor_id, other_id)
	var actor: Resident = household.get_person(actor_id)
	if actor == null:
		return events
	var points: float = relationships.get_shared_points_per_minute() * seconds / LifeStages.SECONDS_PER_MINUTE
	events.append_array(_add_points(actor_id, other_id, points * speed * quality_for(actor, context)))
	return events


## Life-quality multiplier for [param resident] right now.
func quality_for(resident: Resident, context: LifeContext) -> float:
	return rules.quality_multiplier(context.get_happiness(resident.id), context)


## Why [param actor_id] can't do [param interaction_id] with [param other_id]
## now ("" if they can). Money is the caller's check (Economy).
func get_interaction_refusal(actor_id: String, other_id: String, interaction_id: String) -> String:
	var actor: Resident = household.get_person(actor_id)
	var other: Resident = household.get_person(other_id)
	var interaction: Dictionary = relationships.get_interaction(interaction_id)
	if actor == null or other == null or interaction.is_empty():
		return REFUSE_UNKNOWN
	if not stages.is_adult_stage(actor.stage):
		return REFUSE_NOT_ADULT
	var record: Dictionary = household.get_relationship(actor_id, other_id)
	if String(record.get("stage")) == Household.STRANGER:
		return actor.fill_text(REFUSE_NOT_MET, other)
	if not relationships.is_interaction_offered(interaction, record):
		return actor.fill_text(REFUSE_NOT_YET, other)
	var left: float = household.get_cooldown_left(actor_id, other_id, interaction_id)
	if left > 0.0:
		return actor.fill_text(REFUSE_COOLDOWN % ceili(left), other)
	return ""


## Does the interaction (after the caller paid for it): points x life
## quality, the actor's needs it restores, and the cooldown. Returns
## [code]{"points": float, "events": [...]}[/code].
func apply_interaction(actor_id: String, other_id: String, interaction_id: String, context: LifeContext, speed: float = 1.0) -> Dictionary:
	var actor: Resident = household.get_person(actor_id)
	var interaction: Dictionary = relationships.get_interaction(interaction_id)
	if actor == null or interaction.is_empty():
		return {"points": 0.0, "events": []}
	var points: float = float(interaction.get("points", 0.0)) * quality_for(actor, context) * speed
	if _logic != null:
		_logic.restore(actor.needs, interaction.get("restores", {}))
	household.start_cooldown(actor_id, other_id, interaction_id, float(interaction.get("cooldown_seconds", 0.0)))
	return {"points": points, "events": _add_points(actor_id, other_id, points)}


## The pair's status for the UI ([method RelationshipRules.get_status]).
func get_status(actor_id: String, other_id: String, context: LifeContext) -> Dictionary:
	var actor: Resident = household.get_person(actor_id)
	var other: Resident = household.get_person(other_id)
	if actor == null or other == null:
		return {}
	return relationships.get_status(actor, other, household, context, rules)


## The player takes the pair's next step (date, partners, moving in,
## marrying) when [method get_status] says it is ready, or always with
## [param force] (debug). Moving in brings the neighbour home. Returns
## [code]{"ok": bool, "stage": String, "events": [...]}[/code].
func take_step(actor_id: String, other_id: String, context: LifeContext, force: bool = false) -> Dictionary:
	var status: Dictionary = get_status(actor_id, other_id, context)
	if status.is_empty() or (not force and status.get("state") != RelationshipRules.STATE_READY):
		return {"ok": false, "stage": "", "events": []}
	var record: Dictionary = household.get_relationship(actor_id, other_id)
	var stage: String = relationships.take_step(record)
	if stage.is_empty():
		return {"ok": false, "stage": "", "events": []}
	household.set_relationship(actor_id, other_id, record)
	return {"ok": true, "stage": stage, "events": _events_for_new_stage(actor_id, other_id, stage)}


## Sets the pair straight to [param stage] (debug), moving the other
## person in when the stage means living together. Returns the events.
func set_relationship_stage(actor_id: String, other_id: String, stage: String, full_points: bool = false) -> Array[Dictionary]:
	var record: Dictionary = household.get_relationship(actor_id, other_id)
	var before: int = relationships.get_stage_index(String(record.get("stage")))
	relationships.set_stage(record, stage, relationships.get_points_needed(stage) if full_points else 0.0)
	household.set_relationship(actor_id, other_id, record)
	if relationships.get_stage_index(stage) == before:
		return []
	return _events_for_new_stage(actor_id, other_id, stage)


# --- Household changes ---------------------------------------------------------------

## Whether [param parent_id] can welcome a child by [param route]
## ([method HouseholdRules.get_child_status]).
func get_child_status(parent_id: String, route: String, context: LifeContext) -> Dictionary:
	return rules.get_child_status(household.get_member(parent_id), household, context, route)


## A new child joins: adopted, or a baby for a couple. Checks the
## requirements unless [param force]; cost is the caller's (Economy).
## [param child_name] / [param gender] "" pick randomly. Returns
## [code]{"ok": bool, "resident": Resident or null, "events": [...], "missing": [...]}[/code].
func welcome_child(parent_id: String, route: String, child_name: String, gender: String, context: LifeContext, force: bool = false) -> Dictionary:
	var status: Dictionary = get_child_status(parent_id, route, context)
	var parent: Resident = household.get_member(parent_id)
	if parent == null or (not force and not bool(status["ok"])):
		return {"ok": false, "resident": null, "events": [], "missing": status.get("missing", [])}
	var stage: String = rules.get_child_start_stage(route, generator.get_rng().randf())
	var child: Resident = generator.make_person(household.make_id(), stage, gender, household.surname)
	if not child_name.strip_edges().is_empty():
		child.first_name = child_name.strip_edges()
	else:
		rules.give_unique_name(child, household, generator)
	child.parent_ids = [parent.id]
	var co_parent: Resident = status.get("co_parent")
	if co_parent != null:
		child.parent_ids.append(co_parent.id)
	child.generation = parent.generation + 1
	child.origin = Resident.ORIGIN_ADOPTED if route == HouseholdRules.ROUTE_ADOPT else Resident.ORIGIN_BORN
	household.add_member(child)
	return {"ok": true, "resident": child, "missing": [], "events": [
		{"type": EVENT_CHILD, "resident_id": child.id, "parent_ids": child.parent_ids.duplicate(), "route": route}]}


## An adult member moves to their own place in town (becomes a neighbour).
func move_out(resident_id: String) -> Array[Dictionary]:
	if household.move_out(resident_id, stages) == null:
		return []
	return [{"type": EVENT_MOVED_OUT, "resident_id": resident_id}]


## Tops up the named neighbours for a town with [param social_places].
func top_up_neighbours(social_places: int) -> Array[Resident]:
	return rules.top_up_neighbours(household, generator, social_places)


## A suggested first name for a new child of [param gender] (one nobody
## at home or in town has, if a few tries find one).
func suggest_name(gender: String) -> String:
	var suggestion: String = generator.random_first_name(gender)
	for _attempt: int in HouseholdRules.UNIQUE_NAME_ATTEMPTS:
		if not HouseholdRules.is_name_taken(suggestion, household):
			break
		suggestion = generator.random_first_name(gender)
	return suggestion


# --- Internals -----------------------------------------------------------------------

func _add_points(actor_id: String, other_id: String, points: float) -> Array[Dictionary]:
	var record: Dictionary = household.get_relationship(actor_id, other_id)
	var new_stage: String = relationships.add_points(record, points)
	household.set_relationship(actor_id, other_id, record)
	if new_stage.is_empty():
		return []
	return [{"type": EVENT_STAGE, "resident_id": actor_id, "other_id": other_id, "stage": new_stage}]


func _events_for_new_stage(actor_id: String, other_id: String, stage: String) -> Array[Dictionary]:
	var events: Array[Dictionary] = [{"type": EVENT_STAGE, "resident_id": actor_id, "other_id": other_id, "stage": stage}]
	var together: bool = relationships.get_stage_index(stage) >= relationships.get_stage_index(relationships.living_together_stage)
	if together:
		# Whichever of the two lives elsewhere moves in.
		for mover_id: String in [other_id, actor_id]:
			if household.get_neighbour(mover_id) != null and household.move_in(mover_id) != null:
				var stayer: String = actor_id if mover_id == other_id else other_id
				# A partner joins the household's own generation.
				household.get_member(mover_id).generation = household.get_member(stayer).generation
				events.append({"type": EVENT_MOVED_IN, "resident_id": stayer, "other_id": mover_id})
	if stage == relationships.married_stage:
		events.append({"type": EVENT_MARRIED, "resident_id": actor_id, "other_id": other_id})
	return events
