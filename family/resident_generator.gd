## Makes new random residents from the lists in data/family.json:
## name, gender (and so pronouns), whom they are attracted to, personality,
## colours and starting needs.
##
## Node-free and seedable (pass a [RandomNumberGenerator]) so tests and
## debug tools can reproduce a town. Ids are handed out by the caller
## ([method Household.make_id]) so they stay unique within a save.
##
## Attraction is rolled per gender, independently (data "attraction"), so
## same-gender and different-gender couples both arise naturally and
## often; [method make_compatible_with] re-rolls a new neighbour until
## the two could date, which keeps every single adult with someone to meet.
class_name ResidentGenerator
extends RefCounted

## Attempts before [method make_compatible_with] forces compatibility.
const COMPATIBLE_ATTEMPTS: int = 30

## Default gender weight when data lacks one.
const DEFAULT_WEIGHT: float = 1.0

var _table: Dictionary = {}
var _logic: NeedsLogic
var _rng: RandomNumberGenerator
var _stages: LifeStages


## [param family_table] is data/family.json; [param logic] builds needs;
## [param rng] may be seeded (a fresh randomised one is used otherwise).
func _init(family_table: Dictionary, logic: NeedsLogic, rng: RandomNumberGenerator = null) -> void:
	_table = family_table
	_logic = logic
	_stages = LifeStages.new(family_table)
	_rng = rng
	if _rng == null:
		_rng = RandomNumberGenerator.new()
		_rng.randomize()


## The random number generator in use (shared with callers that want the
## same stream, e.g. the child-naming suggestion).
func get_rng() -> RandomNumberGenerator:
	return _rng


## A random person of [param stage] with id [param id]. [param gender] ""
## picks one by weight; [param surname] "" picks a random surname.
func make_person(id: String, stage: String, gender: String = "", surname: String = "") -> Resident:
	var data: Dictionary = {
		"id": id,
		"gender": gender if not gender.is_empty() else random_gender(),
		"stage": stage,
	}
	data["name"] = random_first_name(String(data["gender"]))
	data["surname"] = surname if not surname.is_empty() else random_surname()
	data["attraction"] = random_attraction(String(data["gender"]))
	data["trait"] = _pick(_table.get("traits", {}).keys())
	var appearance: Dictionary = _table.get("appearance", {})
	data["colour"] = String(_pick(appearance.get("body_colours", ["#999999"])))
	data["hair_colour"] = String(_pick(appearance.get("hair_colours", ["#4a3020"])))
	data["needs"] = random_needs()
	var resident: Resident = Resident.from_dict(data, _logic, _table)
	resident.stage_progress = 0.0
	return resident


## A newcomer adult moving to town (a little way into adulthood).
func make_newcomer(id: String) -> Resident:
	var resident: Resident = make_person(id, _stages.get_first_adult_stage())
	var start: Array = Dictionary(_table.get("household", {})).get("start_adult_progress", [0.0, 0.0])
	resident.stage_progress = _rng.randf_range(float(start[0]), float(start[1]))
	resident.origin = Resident.ORIGIN_NEWCOMER
	return resident


## A neighbour: adult (or now and then elder) living elsewhere in town.
func make_neighbour(id: String) -> Resident:
	var elder_chance: float = float(Dictionary(_table.get("neighbours", {})).get("elder_chance", 0.0))
	var stage: String = _stages.get_last_stage() if _rng.randf() < elder_chance else _stages.get_first_adult_stage()
	var resident: Resident = make_person(id, stage)
	resident.stage_progress = _rng.randf_range(0.05, 0.6)
	resident.origin = Resident.ORIGIN_NEIGHBOUR
	return resident


## A neighbour who could date [param resident] (mutual attraction). Tries
## random people first so the population stays natural, then adjusts the
## last one's attraction (and gender, if needed) so it fits.
func make_compatible_with(resident: Resident, id: String) -> Resident:
	var candidate: Resident = null
	for _attempt: int in COMPATIBLE_ATTEMPTS:
		candidate = make_neighbour(id)
		if RelationshipRules.are_mutually_attracted(resident, candidate):
			return candidate
	# Rare: pick a gender the resident is attracted to and make the
	# candidate attracted to the resident's gender.
	if not resident.attraction.is_empty():
		candidate.gender = String(_pick(resident.attraction))
		candidate.first_name = random_first_name(candidate.gender)
	if not candidate.attraction.has(resident.gender):
		candidate.attraction.append(resident.gender)
	candidate.apply_lookups(_table)
	return candidate


# --- Individual rolls ----------------------------------------------------------------

## A gender id picked by the data weights.
func random_gender() -> String:
	var genders: Array = _table.get("genders", [])
	var total: float = 0.0
	for entry: Variant in genders:
		total += float(Dictionary(entry).get("weight", DEFAULT_WEIGHT))
	var roll: float = _rng.randf() * total
	for entry: Variant in genders:
		roll -= float(Dictionary(entry).get("weight", DEFAULT_WEIGHT))
		if roll <= 0.0:
			return String(Dictionary(entry).get("id", ""))
	return String(Dictionary(genders.back()).get("id", "")) if not genders.is_empty() else ""


## A first name suiting [param gender] (or from the shared list).
func random_first_name(gender: String) -> String:
	var names: Dictionary = _table.get("names", {})
	var lists: Dictionary = names.get("first_names", {})
	var any_names: Array = lists.get("any", [])
	var own: Array = lists.get(gender, [])
	var pool: Array = own
	if own.is_empty() or _rng.randf() < float(names.get("any_name_chance", 0.0)):
		pool = any_names
	if gender == "non_binary":
		# Any name suits anyone; non-binary residents draw from every list.
		pool = []
		for list: Variant in lists.values():
			pool.append_array(list)
	return String(_pick(pool)) if not pool.is_empty() else "Sam"


## A random surname.
func random_surname() -> String:
	return String(_pick(Dictionary(_table.get("names", {})).get("surnames", ["Brook"])))


## Gender ids someone of [param own_gender] is attracted to, rolled per
## gender from data "attraction" (never empty).
func random_attraction(own_gender: String) -> Array[String]:
	var chances: Dictionary = _table.get("attraction", {})
	var result: Array[String] = []
	for entry: Variant in _table.get("genders", []):
		var target: String = String(Dictionary(entry).get("id", ""))
		var chance: float = float(chances.get("other_gender_chance", 0.5))
		if target == own_gender:
			chance = float(chances.get("same_gender_chance", 0.5))
		elif target == "non_binary":
			chance = float(chances.get("non_binary_chance", 0.5))
		if _rng.randf() < chance:
			result.append(target)
	if result.is_empty():
		result.append(random_gender())
	return result


## A full needs dictionary with random values in data "start_needs".
func random_needs() -> Dictionary:
	var range_pair: Array = Dictionary(_table.get("household", {})).get("start_needs", [Resident.DEFAULT_START_NEED, Resident.DEFAULT_START_NEED])
	var values: Dictionary = {}
	if _logic == null:
		return values
	for need: String in _logic.get_need_ids():
		values[need] = roundf(_rng.randf_range(float(range_pair[0]), float(range_pair[1])))
	return values


func _pick(options: Array) -> Variant:
	if options.is_empty():
		return ""
	return options[_rng.randi_range(0, options.size() - 1)]
