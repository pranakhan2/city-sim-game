## The household and the people around it (node-free): who lives at home,
## the named neighbours in town, every relationship between them, and the
## family history (people who passed away or moved out).
##
## The model the rest of the family layer works on. [FamilyController]
## (city) and [HomeScene] load it from GameState with
## [method from_game_state] and write it back with [method save_to_game_state];
## tests build it from plain dictionaries with [method from_save].
##
## Saved in two places (save version 2):
## - [code]GameState.family[/code]: the living household members
##   ([method Resident.to_dict] each), so older readers still find them.
## - GameState system section [code]"household"[/code]:
##   [codeblock]
##   {"surname": "Okafor", "next_id": 12, "play_seconds": 5400.0,
##    "neighbours": [Resident dicts], "history": [entries, see below],
##    "relationships": {"r1|r4": {"stage": "friend", "points": 52.0, "met_at": 310.0}},
##    "cooldowns": {"r1|r4|chat": 820.0}}
##   [/codeblock]
##   History entries: {"kind": "memorial" | "moved_out", "id", "name",
##   "surname", "gender", "colour", "generation", "stage", "age",
##   "partner_names": [...], "parents": [...], "at": play seconds}.
## Relationship keys are the two ids sorted and joined with "|", so a pair
## has one record whichever side asks.
class_name Household
extends RefCounted

## GameState system section key.
const SYSTEM_KEY: String = "household"

## History entry kinds.
const HISTORY_MEMORIAL: String = "memorial"
const HISTORY_MOVED_OUT: String = "moved_out"

## Relationship stage everyone starts at.
const STRANGER: String = "stranger"

## Relationship stages that count as being partners, for memorials (ids
## from data/family.json "relationships.stages").
const PARTNER_STAGES: PackedStringArray = ["partner", "living_together", "married"]

## Prefix of generated resident ids.
const ID_PREFIX: String = "r"

## Family name of the household (from its first resident).
var surname: String = ""
## Living household members, oldest first.
var members: Array[Resident] = []
## Named neighbours living elsewhere in town.
var neighbours: Array[Resident] = []
## "a|b" -> {"stage", "points", "met_at"}.
var relationships: Dictionary = {}
## Earlier household members (memorials, moved out), oldest first.
var history: Array[Dictionary] = []
## Next number for [method make_id].
var next_id: int = 1
## Seconds of play (city + home) so far: the clock for cooldowns and history.
var play_seconds: float = 0.0
## "a|b|interaction" -> play seconds when it can be used again.
var cooldowns: Dictionary = {}


# --- Loading and saving -------------------------------------------------------------

## A household from saved data: [param family] is GameState.family,
## [param section] the "household" system section. Saves from before
## residents existed are converted first ([HouseholdMigration]).
static func from_save(family: Array, section: Dictionary, logic: NeedsLogic, family_table: Dictionary) -> Household:
	var household: Household = Household.new()
	var family_entries: Array = family
	var saved: Dictionary = section
	if HouseholdMigration.is_legacy(family, section):
		var converted: Dictionary = HouseholdMigration.convert_legacy(family, family_table)
		family_entries = converted["family"]
		saved = converted["household"]
	household.surname = String(saved.get("surname", ""))
	for entry: Variant in family_entries:
		if entry is Dictionary:
			household.members.append(Resident.from_dict(entry, logic, family_table))
	for entry: Variant in saved.get("neighbours", []):
		if entry is Dictionary:
			household.neighbours.append(Resident.from_dict(entry, logic, family_table))
	var saved_relationships: Variant = saved.get("relationships", {})
	household.relationships = Dictionary(saved_relationships).duplicate(true) if saved_relationships is Dictionary else {}
	for entry: Variant in saved.get("history", []):
		if entry is Dictionary:
			household.history.append(entry)
	household.next_id = maxi(int(saved.get("next_id", 1)), household._highest_id_number() + 1)
	household.play_seconds = float(saved.get("play_seconds", 0.0))
	var saved_cooldowns: Variant = saved.get("cooldowns", {})
	household.cooldowns = Dictionary(saved_cooldowns).duplicate() if saved_cooldowns is Dictionary else {}
	if household.surname.is_empty() and not household.members.is_empty():
		household.surname = household.members[0].surname
	return household


## The household saved in GameState (needs the GameState / GameData autoloads).
static func from_game_state(logic: NeedsLogic) -> Household:
	return from_save(GameState.family, GameState.get_system_data(SYSTEM_KEY),
		logic, GameData.get_table(Resident.FAMILY_TABLE))


## The living members as saved in GameState.family.
func members_to_save() -> Array[Dictionary]:
	var saved: Array[Dictionary] = []
	for member: Resident in members:
		saved.append(member.to_dict())
	return saved


## The "household" system section (everything except the members).
func section_to_save() -> Dictionary:
	var saved_neighbours: Array[Dictionary] = []
	for neighbour: Resident in neighbours:
		saved_neighbours.append(neighbour.to_dict())
	return {
		"surname": surname,
		"next_id": next_id,
		"play_seconds": play_seconds,
		"neighbours": saved_neighbours,
		"relationships": relationships.duplicate(true),
		"history": history.duplicate(true),
		"cooldowns": cooldowns.duplicate(),
	}


## Writes everything to GameState (which autosaves).
func save_to_game_state() -> void:
	GameState.set_system_data(SYSTEM_KEY, section_to_save())
	GameState.set_family(members_to_save())


# --- People --------------------------------------------------------------------------

## A new unique resident id ("r7").
func make_id() -> String:
	var new_id: String = ID_PREFIX + str(next_id)
	next_id += 1
	return new_id


## The household member with [param resident_id], or null.
func get_member(resident_id: String) -> Resident:
	for member: Resident in members:
		if member.id == resident_id:
			return member
	return null


## The neighbour with [param resident_id], or null.
func get_neighbour(resident_id: String) -> Resident:
	for neighbour: Resident in neighbours:
		if neighbour.id == resident_id:
			return neighbour
	return null


## A member or neighbour with [param resident_id], or null.
func get_person(resident_id: String) -> Resident:
	var member: Resident = get_member(resident_id)
	return member if member != null else get_neighbour(resident_id)


## True if [param resident_id] lives at home.
func is_member(resident_id: String) -> bool:
	return get_member(resident_id) != null


## Members in grown-up stages, in household order.
func get_adults(stages: LifeStages) -> Array[Resident]:
	var adults: Array[Resident] = []
	for member: Resident in members:
		if stages.is_adult_stage(member.stage):
			adults.append(member)
	return adults


## The household's lead: the first grown-up member (else the first member,
## else null). Onboarding speaks with their voice.
func get_lead(stages: LifeStages) -> Resident:
	var adults: Array[Resident] = get_adults(stages)
	if not adults.is_empty():
		return adults[0]
	return members[0] if not members.is_empty() else null


## Adds [param resident] to the household (first-time newcomer, a child...).
func add_member(resident: Resident) -> void:
	members.append(resident)
	if surname.is_empty():
		surname = resident.surname


## Adds a neighbour to town.
func add_neighbour(resident: Resident) -> void:
	neighbours.append(resident)


## A neighbour moves in with the household (their relationships carry on).
## Returns the new member, or null if they are not a neighbour.
func move_in(neighbour_id: String) -> Resident:
	var neighbour: Resident = get_neighbour(neighbour_id)
	if neighbour == null:
		return null
	neighbours.erase(neighbour)
	neighbour.origin = Resident.ORIGIN_MOVED_IN
	members.append(neighbour)
	return neighbour


## An adult member moves to their own place in town: they become a
## neighbour (still known and loved) and a history entry remembers them.
func move_out(member_id: String, stages: LifeStages) -> Resident:
	var member: Resident = get_member(member_id)
	if member == null:
		return null
	history.append(_history_entry(member, HISTORY_MOVED_OUT, stages))
	members.erase(member)
	neighbours.append(member)
	return member


## [param resident_id] passes away: they leave the household or the town,
## a memorial entry joins the history and their relationships are let go
## (the memorial keeps their partner's name). Returns the memorial entry
## ({} if nobody had that id).
func pass_away(resident_id: String, stages: LifeStages) -> Dictionary:
	var person: Resident = get_person(resident_id)
	if person == null:
		return {}
	var entry: Dictionary = _history_entry(person, HISTORY_MEMORIAL, stages)
	if is_member(resident_id):
		history.append(entry)
		members.erase(person)
	else:
		neighbours.erase(person)
	_forget_relationships(resident_id)
	return entry


## A neighbour leaves town without a trace (debug "new neighbours").
func remove_neighbour(neighbour_id: String) -> void:
	var neighbour: Resident = get_neighbour(neighbour_id)
	if neighbour != null:
		neighbours.erase(neighbour)
		_forget_relationships(neighbour_id)


## Forgets everyone and everything (debug "new first resident"): the next
## [method HouseholdLife.ensure_someone_lives_here] starts a fresh story.
func clear_everything() -> void:
	surname = ""
	members.clear()
	neighbours.clear()
	relationships.clear()
	history.clear()
	cooldowns.clear()


## True when nobody lives at home (a newcomer should arrive).
func is_empty() -> bool:
	return members.is_empty()


## Starts the next chapter after everyone has passed: [param newcomer]
## moves in, the household takes their surname. History stays.
func welcome_newcomer(newcomer: Resident) -> void:
	newcomer.generation = get_next_generation()
	members.append(newcomer)
	surname = newcomer.surname


## One more than the highest generation anyone in the household (or its
## history) has reached, for a newcomer who carries the story on.
func get_next_generation() -> int:
	var highest: int = 0
	for member: Resident in members:
		highest = maxi(highest, member.generation)
	for entry: Dictionary in history:
		highest = maxi(highest, int(entry.get("generation", 0)))
	return highest + 1


## Children of [param resident_id] (members, neighbours and remembered).
func get_child_names(resident_id: String) -> PackedStringArray:
	var names: PackedStringArray = []
	for person: Resident in members + neighbours:
		if person.parent_ids.has(resident_id):
			names.append(person.first_name)
	for entry: Dictionary in history:
		if entry.get("kind") == HISTORY_MEMORIAL and Array(entry.get("parents", [])).has(resident_id):
			names.append(String(entry.get("name", "")))
	return names


## A first name for [param resident_id] wherever they are (members,
## neighbours, history); "" if unknown.
func get_name_of(resident_id: String) -> String:
	var person: Resident = get_person(resident_id)
	if person != null:
		return person.first_name
	for entry: Dictionary in history:
		if String(entry.get("id", "")) == resident_id:
			return String(entry.get("name", ""))
	return ""


# --- Relationships -------------------------------------------------------------------

## The key of the pair's record ("r1|r4").
static func relationship_key(a_id: String, b_id: String) -> String:
	return a_id + "|" + b_id if a_id < b_id else b_id + "|" + a_id


## The pair's record (a fresh stranger record if they never met; changing
## it does nothing until [method set_relationship]).
func get_relationship(a_id: String, b_id: String) -> Dictionary:
	var saved: Variant = relationships.get(relationship_key(a_id, b_id))
	if saved is Dictionary:
		return saved
	return {"stage": STRANGER, "points": 0.0, "met_at": -1.0}


## Stores the pair's record.
func set_relationship(a_id: String, b_id: String, record: Dictionary) -> void:
	relationships[relationship_key(a_id, b_id)] = record


## Stage of the pair ("stranger" if they never met).
func get_stage(a_id: String, b_id: String) -> String:
	return String(get_relationship(a_id, b_id).get("stage", STRANGER))


## Everyone [param resident_id] has a relationship with: other id -> record.
func get_relationships_of(resident_id: String) -> Dictionary:
	var result: Dictionary = {}
	for key: Variant in relationships:
		var ids: PackedStringArray = String(key).split("|")
		if ids.size() == 2 and (ids[0] == resident_id or ids[1] == resident_id):
			result[ids[1] if ids[0] == resident_id else ids[0]] = relationships[key]
	return result


## The person [param resident_id] is romantically with (stage at least
## [param romantic_from] in [param stage_order]), or "".
func get_partner_id(resident_id: String, stage_order: Array[String], romantic_from: String) -> String:
	var threshold: int = stage_order.find(romantic_from)
	var best_id: String = ""
	var best_index: int = -1
	var mine: Dictionary = get_relationships_of(resident_id)
	for other_id: Variant in mine:
		var index: int = stage_order.find(String(Dictionary(mine[other_id]).get("stage", STRANGER)))
		if index >= threshold and index > best_index and get_person(String(other_id)) != null:
			best_index = index
			best_id = String(other_id)
	return best_id


## Play seconds until the pair can use [param interaction_id] again (0 = now).
func get_cooldown_left(a_id: String, b_id: String, interaction_id: String) -> float:
	var ready_at: float = float(cooldowns.get(relationship_key(a_id, b_id) + "|" + interaction_id, 0.0))
	return maxf(0.0, ready_at - play_seconds)


## Starts the pair's cooldown for [param interaction_id].
func start_cooldown(a_id: String, b_id: String, interaction_id: String, seconds: float) -> void:
	cooldowns[relationship_key(a_id, b_id) + "|" + interaction_id] = play_seconds + seconds


# --- Internals -----------------------------------------------------------------------

func _forget_relationships(resident_id: String) -> void:
	for key: Variant in relationships.keys():
		if String(key).split("|").has(resident_id):
			relationships.erase(key)
	for key: Variant in cooldowns.keys():
		if String(key).split("|").has(resident_id):
			cooldowns.erase(key)


func _history_entry(person: Resident, kind: String, stages: LifeStages) -> Dictionary:
	var partner_names: PackedStringArray = []
	var mine: Dictionary = get_relationships_of(person.id)
	for other_id: Variant in mine:
		var stage: String = String(Dictionary(mine[other_id]).get("stage", ""))
		if PARTNER_STAGES.has(stage):
			partner_names.append(get_name_of(String(other_id)))
	return {
		"kind": kind,
		"id": person.id,
		"name": person.first_name,
		"surname": person.surname,
		"gender": person.gender,
		"colour": person.colour.to_html(false),
		"generation": person.generation,
		"stage": person.stage,
		"age": stages.get_age_years(person) if stages != null else 0,
		"partner_names": Array(partner_names),
		"parents": person.parent_ids.duplicate(),
		"child_names": Array(get_child_names(person.id)),
		"at": play_seconds,
	}


func _highest_id_number() -> int:
	var highest: int = 0
	var ids: Array[String] = []
	for person: Resident in members + neighbours:
		ids.append(person.id)
	for entry: Dictionary in history:
		ids.append(String(entry.get("id", "")))
	for resident_id: String in ids:
		if resident_id.begins_with(ID_PREFIX) and resident_id.substr(ID_PREFIX.length()).is_valid_int():
			highest = maxi(highest, int(resident_id.substr(ID_PREFIX.length())))
	return highest
