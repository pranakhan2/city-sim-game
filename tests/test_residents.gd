## Smoke tests for the household layer's node-free rules: generating
## residents (incl. attraction checked both ways), relationship stage
## gates, ageing and succession, adoption rules and converting a version 1
## (three-member family) save.
extends TestCase

var _table: Dictionary
var _logic: NeedsLogic
var _rng: RandomNumberGenerator


func before_each() -> void:
	_table = GameData.get_table(Resident.FAMILY_TABLE)
	_logic = NeedsLogic.from_game_data()
	_rng = RandomNumberGenerator.new()
	_rng.seed = 1234


func _life() -> HouseholdLife:
	return HouseholdLife.new(Household.new(), _logic, _table, [{"min": 0.35, "name": "Cosy"}, {"min": 0.0, "name": "None"}], _rng)


## A context where everything is going well.
func _good_context(life: HouseholdLife) -> LifeContext:
	var context: LifeContext = LifeContext.new()
	for person: Resident in life.household.members + life.household.neighbours:
		context.happiness[person.id] = 90.0
	context.home_comfort = 0.8
	context.social_places = 4
	context.sleeping_places = 6
	context.meeting_place_name = "Corner Café"
	return context


func _person(id: String, gender: String, attraction: Array[String], stage: String = "adult") -> Resident:
	var person: Resident = Resident.from_dict({"id": id, "name": id.capitalize(), "gender": gender, "stage": stage}, _logic, _table)
	person.attraction = attraction
	return person


func test_generated_residents_are_valid() -> void:
	var generator: ResidentGenerator = ResidentGenerator.new(_table, _logic, _rng)
	var gender_ids: Array = []
	for entry: Dictionary in _table["genders"]:
		gender_ids.append(entry["id"])
	var seen_same: bool = false
	for index: int in 200:
		var person: Resident = generator.make_newcomer("r%d" % index)
		assert_true(gender_ids.has(person.gender), "known gender")
		assert_false(person.first_name.is_empty() or person.surname.is_empty(), "named")
		assert_false(person.attraction.is_empty(), "attracted to someone")
		assert_eq(person.stage, "adult", "newcomers are adults")
		assert_eq(person.needs.size(), _logic.get_need_ids().size(), "every need")
		assert_true(_table["traits"].has(person.trait_id), "known trait")
		seen_same = seen_same or person.is_attracted_to(person.gender)
	assert_true(seen_same, "same-gender attraction arises")


func test_attraction_is_checked_both_ways() -> void:
	var maya: Resident = _person("maya", "woman", ["woman"])
	var jo: Resident = _person("jo", "woman", ["man"])
	var sam: Resident = _person("sam", "non_binary", ["woman"])
	assert_false(RelationshipRules.are_mutually_attracted(maya, jo), "one-sided is not mutual")
	assert_false(RelationshipRules.are_mutually_attracted(jo, maya), "same answer from the other side")
	maya.attraction = ["woman", "non_binary"]
	assert_true(RelationshipRules.are_mutually_attracted(maya, sam), "mutual")
	assert_true(RelationshipRules.are_mutually_attracted(sam, maya), "symmetric")
	var generator: ResidentGenerator = ResidentGenerator.new(_table, _logic, _rng)
	for index: int in 50:
		var match_for_jo: Resident = generator.make_compatible_with(jo, "c%d" % index)
		assert_true(RelationshipRules.are_mutually_attracted(jo, match_for_jo), "compatible candidate")


func test_pronouns_fill_text() -> void:
	var sam: Resident = _person("sam", "non_binary", ["woman"])
	var ines: Resident = _person("ines", "woman", ["man"])
	assert_eq(sam.fill_text("{They} {is} home and love{s} it"), "They are home and love it", "plural verbs")
	assert_eq(ines.fill_text("{They} {is} home and love{s} {their} cat"), "She is home and loves her cat", "singular")
	assert_eq(sam.fill_text("{name} likes {other_name}", ines), "Sam likes Ines", "two people")


func test_friendship_grows_and_not_attracted_stays_friends() -> void:
	var life: HouseholdLife = _life()
	var maya: Resident = _person("r1", "woman", ["man"])
	var jo: Resident = _person("r2", "woman", ["woman"])
	life.household.add_member(maya)
	life.household.add_neighbour(jo)
	var context: LifeContext = _good_context(life)
	assert_eq(life.get_status("r1", "r2", context)["state"], RelationshipRules.STATE_NOT_MET, "strangers")
	life.add_shared_time("r1", "r2", 600.0, context)
	assert_eq(life.household.get_stage("r1", "r2"), "friend", "time together makes friends")
	life.add_shared_time("r1", "r2", 6000.0, context)
	var status: Dictionary = life.get_status("r1", "r2", context)
	assert_eq(status["state"], RelationshipRules.STATE_FRIENDS, "stays friends without mutual attraction")
	assert_false(life.take_step("r1", "r2", context)["ok"], "no date offered")


func test_stage_gates_and_moving_in_marriage() -> void:
	var life: HouseholdLife = _life()
	life.household.add_member(_person("r1", "man", ["man"]))
	life.household.add_neighbour(_person("r2", "man", ["man", "woman"]))
	var context: LifeContext = _good_context(life)
	life.set_relationship_stage("r1", "r2", "friend", true)
	context.happiness["r1"] = 30.0
	var blocked: Dictionary = life.get_status("r1", "r2", context)
	assert_eq(blocked["state"], RelationshipRules.STATE_BLOCKED, "unhappy: gated")
	assert_true(String(blocked["hint"]).contains("happiness"), "hint names the step: " + String(blocked["hint"]))
	context.happiness["r1"] = 90.0
	assert_true(life.take_step("r1", "r2", context)["ok"], "ask on a date")
	life.set_relationship_stage("r1", "r2", "partner", true)
	context.sleeping_places = 1
	var no_bed: Dictionary = life.get_status("r1", "r2", context)
	assert_eq(no_bed["state"], RelationshipRules.STATE_BLOCKED, "needs a bed for two")
	assert_true(String(no_bed["hint"]).contains("bed"), "bed hint: " + String(no_bed["hint"]))
	context.sleeping_places = 2
	var step: Dictionary = life.take_step("r1", "r2", context)
	assert_true(step["ok"], "moves in")
	assert_true(life.household.is_member("r2"), "partner lives at home")
	life.set_relationship_stage("r1", "r2", "living_together", true)
	var events: Array = life.take_step("r1", "r2", context)["events"]
	assert_true(events.any(func(event: Dictionary) -> bool: return event["type"] == HouseholdLife.EVENT_MARRIED), "wedding event")


func test_adoption_rules() -> void:
	var life: HouseholdLife = _life()
	life.household.add_member(_person("r1", "non_binary", ["woman"]))
	var context: LifeContext = _good_context(life)
	var single: Dictionary = life.get_child_status("r1", HouseholdRules.ROUTE_ADOPT, context)
	assert_false(single["ok"], "a single parent needs a friend first")
	assert_false(life.get_child_status("r1", HouseholdRules.ROUTE_BABY, context)["ok"], "baby needs a couple")
	life.household.add_neighbour(_person("r2", "man", ["woman"]))
	life.set_relationship_stage("r1", "r2", "friend")
	assert_true(life.get_child_status("r1", HouseholdRules.ROUTE_ADOPT, context)["ok"], "single adult may adopt")
	context.sleeping_places = 1
	assert_false(life.get_child_status("r1", HouseholdRules.ROUTE_ADOPT, context)["ok"], "needs a bed")
	context.sleeping_places = 6
	var result: Dictionary = life.welcome_child("r1", HouseholdRules.ROUTE_ADOPT, "Lumi", "", context)
	assert_true(result["ok"], "adopted")
	var child: Resident = result["resident"]
	assert_eq(child.first_name, "Lumi", "named by the player")
	assert_eq(child.parent_ids, ["r1"] as Array[String], "parent link")
	assert_eq(child.generation, 2, "next generation")


func test_ageing_passing_and_newcomer() -> void:
	var life: HouseholdLife = _life()
	assert_eq(life.ensure_someone_lives_here()[0]["type"], HouseholdLife.EVENT_FIRST_RESIDENT, "first resident")
	var lead: Resident = life.household.members[0]
	var events: Array[Dictionary] = []
	for _step: int in 2000:
		events.append_array(life.advance_time(60.0, 10.0))
		if events.any(func(event: Dictionary) -> bool: return event["type"] == HouseholdLife.EVENT_NEWCOMER):
			break
	assert_true(events.any(func(event: Dictionary) -> bool: return event["type"] == HouseholdLife.EVENT_GREW_UP and event["stage"] == "elder"), "became an elder")
	assert_true(events.any(func(event: Dictionary) -> bool: return event["type"] == HouseholdLife.EVENT_PASSED), "passed")
	assert_eq(life.household.members.size(), 1, "a newcomer lives here")
	assert_false(life.household.members[0].id == lead.id, "someone new")
	assert_eq(life.household.history[0]["name"], lead.first_name, "remembered in the history")
	assert_eq(life.household.members[0].generation, 2, "the story carries on")


func test_paused_and_indoor_ageing() -> void:
	var life: HouseholdLife = _life()
	life.ensure_someone_lives_here()
	var lead: Resident = life.household.members[0]
	var before: float = lead.stage_progress
	life.advance_time(600.0, 0.0)
	assert_eq(lead.stage_progress, before, "paused ageing")
	life.stages.set_stage(lead, "elder", 0.99)
	life.advance_time(60000.0, 1.0, false)
	assert_true(life.household.is_member(lead.id), "nobody passes indoors")


func test_child_grows_up_and_heir_continues() -> void:
	var life: HouseholdLife = _life()
	var parent: Resident = _person("r1", "woman", ["man"], "elder")
	life.household.add_member(parent)
	var child: Resident = _person("r2", "man", ["woman"], "child")
	child.parent_ids = ["r1"]
	life.household.add_member(child)
	life.stages.set_stage(parent, "elder", 0.999)
	var events: Array[Dictionary] = life.advance_time(3600.0, 1.0)
	assert_true(events.any(func(event: Dictionary) -> bool: return event["type"] == HouseholdLife.EVENT_PASSED), "elder passes")
	assert_false(events.any(func(event: Dictionary) -> bool: return event["type"] == HouseholdLife.EVENT_NEWCOMER), "the heir carries on")
	life.advance_time(life.stages.get_stage_seconds("child") + 1.0, 1.0)
	life.advance_time(life.stages.get_stage_seconds("teen") + 1.0, 1.0)
	assert_eq(child.stage, "adult", "grew up")
	assert_eq(life.household.get_lead(life.stages).id, "r2", "now the lead")


func test_version_1_save_migrates() -> void:
	var v1_state: Dictionary = {
		"resources": {"coins": 400},
		"city_xp": 50,
		"buildings": [],
		"family": [
			{"id": "ada", "name": "Ada", "colour": "#d9534f", "hair_colour": "#5a3522", "scale": 1.0, "trait": "foodie", "needs": {"hunger": 44.0}, "bonus_times": {"hunger": 100.0}},
			{"id": "rowan", "name": "Rowan", "colour": "#3f7cc4", "hair_colour": "#2b2b2b", "scale": 1.05, "trait": "homebody", "needs": {}},
			{"id": "pip", "name": "Pip", "colour": "#f0ad4e", "hair_colour": "#c8732a", "scale": 0.75, "trait": "chatterbox", "needs": {}},
		],
		"systems": {"family": {"xp_today": 3}},
	}
	var file: FileAccess = FileAccess.open(SaveManager.save_path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": 1, "saved_at": 0, "state": v1_state}))
	file.close()
	assert_true(SaveManager.load_game(), "old save loads")
	var household: Household = Household.from_game_state(_logic)
	assert_eq(household.surname, "Pebblebrook", "surname kept")
	assert_eq(household.members.size(), 3, "everyone kept")
	var ada: Resident = household.get_member("ada")
	assert_eq(ada.needs["hunger"], 44.0, "needs kept")
	assert_eq(ada.pronoun("they"), "she", "pronouns")
	assert_eq(household.get_member("pip").stage, "child", "small member is a child")
	assert_eq(household.get_member("pip").parent_ids, ["ada", "rowan"] as Array[String], "parents")
	assert_eq(household.get_stage("ada", "rowan"), "married", "the couple")
	# The same conversion runs for imported old JSON without the version.
	var direct: Household = Household.from_save(v1_state["family"], {}, _logic, _table)
	assert_eq(direct.members.size(), 3, "defensive conversion")
	SaveManager.delete_save()


func test_household_save_round_trip() -> void:
	var life: HouseholdLife = _life()
	life.ensure_someone_lives_here()
	life.top_up_neighbours(2)
	var lead: Resident = life.household.members[0]
	life.meet(lead.id, life.household.neighbours[0].id)
	var saved_family: Array = JSON.parse_string(JSON.stringify(life.household.members_to_save()))
	var saved_section: Dictionary = JSON.parse_string(JSON.stringify(life.household.section_to_save()))
	var copy: Household = Household.from_save(saved_family, saved_section, _logic, _table)
	assert_eq(copy.members_to_save(), life.household.members_to_save(), "members")
	assert_eq(copy.neighbours.size(), life.household.neighbours.size(), "neighbours")
	assert_eq(copy.get_stage(lead.id, life.household.neighbours[0].id), "acquaintance", "relationship")
	assert_true(life.rules.count_possible_partners(lead, copy) >= 2, "someone to meet")
