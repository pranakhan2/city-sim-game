## Debug-panel controls for the household (tab "Family"), registered
## through DebugMode's registry - see docs/ARCHITECTURE.md "Debug mode".
##
## Lets a tester skip through the whole life arc in minutes: speed up
## ageing and friendships, pick a resident and a neighbour, push their
## relationship along (meet, next stage, wedding), welcome a child now,
## move someone to the next life stage, make someone pass away (and see
## the newcomer arrive), start over with a new random resident, roll new
## neighbours, and set needs.
##
## Everything goes through the household's own rules ([HouseholdLife]),
## with "force" where a gate would stop it. In the city the live
## [FamilyController] (node "Family") is changed, so moments, characters
## and toasts appear exactly as in play. Elsewhere (home, menus,
## mini-games) the saved household in GameState is changed; the city
## picks it up when it opens (moments are then skipped).
class_name FamilyDebug
extends RefCounted

const TITLE: String = "Family"
const ORDER: int = 70

## Name of the FamilyController node city.gd adds to the city scene.
const CONTROLLER_NODE: String = "Family"

## Values used by the "all needs" buttons (needs run 0..100).
const NEED_MAX: float = 100.0
const NEED_LOW: float = 15.0
const NEED_MIN: float = 0.0

## Time-lapse slider ranges (x normal speed).
const AGING_MAX: float = 300.0
const RELATIONSHIP_MAX: float = 50.0

const HEADING_SPEED: String = "Speed"
const HEADING_WHO: String = "Who"
const HEADING_LIFE: String = "Life"
const HEADING_LOVE: String = "Friends and love"
const HEADING_NEEDS: String = "Needs"
const AGING_TEXT: String = "Ageing speed (x)"
const RELATIONSHIP_TEXT: String = "Friendship speed (x)"
const PAUSE_TEXT: String = "Pause ageing (setting)"
const RESIDENT_TEXT: String = "Resident: %s  (tap for next)"
const NEIGHBOUR_TEXT: String = "Other: %s  (tap for next)"
const NOBODY: String = "-"
const NEXT_STAGE_TEXT: String = "Next life stage"
const NEAR_END_TEXT: String = "Almost at the end of this stage"
const PASS_TEXT: String = "Pass away (selected resident)"
const PASS_ALL_TEXT: String = "Everyone passes (newcomer arrives)"
const RESTART_TEXT: String = "Start over: new random resident"
const MEET_TEXT: String = "Meet now"
const READY_TEXT: String = "Ready for next step (full points)"
const STEP_TEXT: String = "Take next step now (forced)"
const WEDDING_TEXT: String = "Wedding now (with partner or other)"
const ADOPT_TEXT: String = "Adopt a child now"
const BABY_TEXT: String = "Baby now (needs a partner at home)"
const NEW_NEIGHBOURS_TEXT: String = "New neighbours"
const ALL_MAX_TEXT: String = "All needs full"
const ALL_LOW_TEXT: String = "All needs low (%d)"
const ALL_ZERO_TEXT: String = "All needs empty"
const NEED_SLIDER_TEXT: String = "%s (everyone)"
const HOME_TEXT: String = "Everyone home now (city only)"
const NOT_IN_CITY: String = "Open the city to send everyone home"
const SENT_HOME: String = "Everyone is home"
const DONE: String = "Done"
const NOT_POSSIBLE: String = "Not possible: %s"
const NO_RESIDENT: String = "Pick a resident first"
const NO_OTHER: String = "Pick someone else first"
const NO_PARTNER: String = "Needs a partner living at home"
const LAST_STAGE: String = "Already at the last life stage"
const SAVED_OUTSIDE: String = "Saved - the city shows it when it opens"
const INFO_MEMBER: String = "%s %s: %s %d (%d%% of stage)"
const INFO_OTHER: String = "%s -> %s: %s (%d/%d)"
const INFO_TOTALS: String = "Home %d/%d, neighbours %d, history %d, played %dm"

## Selected resident / other person (ids; "" = first available).
static var _resident_id: String = ""
static var _other_id: String = ""


## Registers the tab (called by DebugMode when debug mode first turns on).
static func register_debug_controls() -> void:
	DebugMode.register_section(TITLE, _build, ORDER)


static func _build(container: VBoxContainer) -> void:
	DebugPanel.add_live_label(container, describe)
	container.add_child(DebugPanel.make_heading(HEADING_SPEED))
	container.add_child(_slider(AGING_TEXT, 0.0, AGING_MAX,
		func() -> float: return DebugCheats.aging_multiplier,
		func(value: float) -> void: DebugCheats.aging_multiplier = value))
	container.add_child(_slider(RELATIONSHIP_TEXT, 1.0, RELATIONSHIP_MAX,
		func() -> float: return DebugCheats.relationship_multiplier,
		func(value: float) -> void: DebugCheats.relationship_multiplier = value))
	var pause: CheckButton = CheckButton.new()
	pause.text = PAUSE_TEXT
	pause.custom_minimum_size.y = DebugPanel.MIN_TARGET_HEIGHT
	pause.button_pressed = GameSettings.is_aging_paused()
	pause.toggled.connect(GameSettings.set_aging_paused)
	container.add_child(pause)

	container.add_child(DebugPanel.make_heading(HEADING_WHO))
	var resident_button: Button = DebugPanel.make_button("", cycle_resident)
	container.add_child(resident_button)
	var other_button: Button = DebugPanel.make_button("", cycle_other)
	container.add_child(other_button)
	DebugPanel.add_refresher(container, func() -> void:
		var life: HouseholdLife = _life()
		var resident: Resident = _selected_resident(life)
		var other: Resident = _selected_other(life)
		resident_button.text = RESIDENT_TEXT % (resident.first_name if resident != null else NOBODY)
		other_button.text = NEIGHBOUR_TEXT % (other.first_name if other != null else NOBODY))

	container.add_child(DebugPanel.make_heading(HEADING_LIFE))
	container.add_child(DebugPanel.make_button_row([[NEXT_STAGE_TEXT, next_life_stage], [NEAR_END_TEXT, near_stage_end]]))
	container.add_child(DebugPanel.make_button_row([[ADOPT_TEXT, welcome_child.bind(HouseholdRules.ROUTE_ADOPT)], [BABY_TEXT, welcome_child.bind(HouseholdRules.ROUTE_BABY)]]))
	container.add_child(DebugPanel.make_confirm_button(PASS_TEXT, pass_selected))
	container.add_child(DebugPanel.make_confirm_button(PASS_ALL_TEXT, pass_everyone))
	container.add_child(DebugPanel.make_confirm_button(RESTART_TEXT, start_over))

	container.add_child(DebugPanel.make_heading(HEADING_LOVE))
	container.add_child(DebugPanel.make_button_row([[MEET_TEXT, meet_now], [READY_TEXT, fill_points]]))
	container.add_child(DebugPanel.make_button_row([[STEP_TEXT, force_step], [WEDDING_TEXT, wedding_now]]))
	container.add_child(DebugPanel.make_button(NEW_NEIGHBOURS_TEXT, new_neighbours))

	container.add_child(DebugPanel.make_heading(HEADING_NEEDS))
	container.add_child(DebugPanel.make_button_row([[ALL_MAX_TEXT, set_all_needs.bind(NEED_MAX)], [ALL_LOW_TEXT % roundi(NEED_LOW), set_all_needs.bind(NEED_LOW)]]))
	container.add_child(DebugPanel.make_button_row([[ALL_ZERO_TEXT, set_all_needs.bind(NEED_MIN)], [HOME_TEXT, send_everyone_home]]))
	var logic: NeedsLogic = NeedsLogic.from_game_data()
	for need: String in logic.get_need_ids():
		container.add_child(_slider(NEED_SLIDER_TEXT % logic.get_need_name(need), NEED_MIN, NEED_MAX,
			average_need.bind(need), func(value: float) -> void: set_need(need, value)))


## A labelled slider row whose value follows [param getter]() while shown.
static func _slider(label_text: String, min_value: float, max_value: float, getter: Callable, setter: Callable) -> VBoxContainer:
	var box: VBoxContainer = VBoxContainer.new()
	var label: Label = DebugPanel.make_label("")
	box.add_child(label)
	var slider: HSlider = HSlider.new()
	slider.min_value = min_value
	slider.max_value = max_value
	slider.step = 1.0
	slider.custom_minimum_size.y = DebugPanel.MIN_TARGET_HEIGHT
	slider.value = float(getter.call())
	slider.value_changed.connect(setter)
	box.add_child(slider)
	DebugPanel.add_refresher(box, func() -> void:
		var value: float = float(getter.call())
		label.text = "%s: %d" % [label_text, roundi(value)]
		if not slider.has_focus() and not is_equal_approx(slider.value, value):
			slider.set_value_no_signal(value))
	label.text = "%s: %d" % [label_text, roundi(float(getter.call()))]
	return box


# --- Info -------------------------------------------------------------------------------

## Several lines: each resident's stage and age, the selected pair's
## relationship, and household totals.
static func describe() -> String:
	var life: HouseholdLife = _life()
	var household: Household = life.household
	var lines: PackedStringArray = []
	for member: Resident in household.members:
		lines.append(INFO_MEMBER % [member.first_name, member.surname, life.stages.get_stage_name(member.stage),
			life.stages.get_age_years(member), roundi(member.stage_progress * 100.0)])
	var resident: Resident = _selected_resident(life)
	var other: Resident = _selected_other(life)
	if resident != null and other != null:
		var record: Dictionary = household.get_relationship(resident.id, other.id)
		var stage: String = String(record.get("stage", Household.STRANGER))
		lines.append(INFO_OTHER % [resident.first_name, other.first_name, life.relationships.get_stage_name(stage),
			roundi(float(record.get("points", 0.0))), roundi(life.relationships.get_points_needed(stage))])
	lines.append(INFO_TOTALS % [household.members.size(), life.rules.cap, household.neighbours.size(),
		household.history.size(), roundi(household.play_seconds / LifeStages.SECONDS_PER_MINUTE)])
	return "\n".join(lines)


# --- Selection ------------------------------------------------------------------------

## Selects the next resident at home.
static func cycle_resident() -> void:
	_resident_id = _next_id(_life().household.members, _resident_id)


## Selects the next other person (neighbours, then other residents).
static func cycle_other() -> void:
	var life: HouseholdLife = _life()
	_other_id = _next_id(_others(life), _other_id)


static func _next_id(people: Array[Resident], current: String) -> String:
	if people.is_empty():
		return ""
	var index: int = -1
	for i: int in people.size():
		if people[i].id == current:
			index = i
	return people[(index + 1) % people.size()].id


static func _others(life: HouseholdLife) -> Array[Resident]:
	var resident: Resident = _selected_resident(life)
	var people: Array[Resident] = []
	for person: Resident in life.household.neighbours + life.household.members:
		if person != resident:
			people.append(person)
	return people


static func _selected_resident(life: HouseholdLife) -> Resident:
	var resident: Resident = life.household.get_member(_resident_id)
	if resident == null:
		resident = life.household.get_lead(life.stages)
	return resident


static func _selected_other(life: HouseholdLife) -> Resident:
	var others: Array[Resident] = _others(life)
	for person: Resident in others:
		if person.id == _other_id:
			return person
	return others[0] if not others.is_empty() else null


# --- Life -------------------------------------------------------------------------------

## The selected resident moves on to the next life stage now.
static func next_life_stage() -> void:
	var life: HouseholdLife = _life()
	var resident: Resident = _selected_resident(life)
	if resident == null:
		DebugMode.show_message(NO_RESIDENT)
		return
	var next: String = life.stages.get_next_stage(resident.stage)
	if next.is_empty():
		DebugMode.show_message(LAST_STAGE)
		return
	life.stages.set_stage(resident, next)
	_finish(life, [{"type": HouseholdLife.EVENT_GREW_UP, "resident_id": resident.id, "stage": next}])


## The selected resident is a few seconds from the end of their stage
## (an elder's last moments, a child about to be a teen).
static func near_stage_end() -> void:
	var life: HouseholdLife = _life()
	var resident: Resident = _selected_resident(life)
	if resident == null:
		DebugMode.show_message(NO_RESIDENT)
		return
	resident.stage_progress = 0.99
	_finish(life, [])


## The selected resident passes away now (gently, as in play).
static func pass_selected() -> void:
	var life: HouseholdLife = _life()
	var resident: Resident = _selected_resident(life)
	if resident == null:
		DebugMode.show_message(NO_RESIDENT)
		return
	_resident_id = ""
	_finish(life, life.pass_away(resident.id))


## Everyone at home passes away: the history keeps them and a newcomer arrives.
static func pass_everyone() -> void:
	var life: HouseholdLife = _life()
	var events: Array[Dictionary] = []
	for member: Resident in life.household.members.duplicate():
		if life.household.is_member(member.id):
			events.append_array(life.pass_away(member.id))
	_resident_id = ""
	_finish(life, events)


## Forgets the whole household story and starts again with a new random
## resident (city and home stay as they are).
static func start_over() -> void:
	var life: HouseholdLife = _life()
	life.household.clear_everything()
	var events: Array[Dictionary] = life.ensure_someone_lives_here()
	life.top_up_neighbours(_social_places())
	_resident_id = ""
	_other_id = ""
	_finish(life, events)


## A child joins the selected resident now (requirements skipped; no cost).
static func welcome_child(route: String) -> void:
	var life: HouseholdLife = _life()
	var resident: Resident = _selected_resident(life)
	if resident == null or not life.stages.is_adult_stage(resident.stage):
		DebugMode.show_message(NO_RESIDENT)
		return
	if route == HouseholdRules.ROUTE_BABY and life.rules.get_co_parent(resident, life.household) == null:
		DebugMode.show_message(NO_PARTNER)
		return
	var result: Dictionary = life.welcome_child(resident.id, route, "", "", _context(), true)
	_finish(life, result["events"])


# --- Friends and love -----------------------------------------------------------------

## The selected pair meet now.
static func meet_now() -> void:
	var pair: Array = _pair()
	if pair.is_empty():
		return
	var life: HouseholdLife = pair[0]
	_finish(life, life.meet(String(pair[1]), String(pair[2])))


## The pair have all the points their current stage needs (any gates,
## like happiness or a spare bed, still apply).
static func fill_points() -> void:
	var pair: Array = _pair()
	if pair.is_empty():
		return
	var life: HouseholdLife = pair[0]
	var events: Array[Dictionary] = life.meet(String(pair[1]), String(pair[2]))
	var stage: String = life.household.get_stage(String(pair[1]), String(pair[2]))
	life.set_relationship_stage(String(pair[1]), String(pair[2]), stage, true)
	_finish(life, events)


## The pair take their next step now, gates or not (moving in, wedding...).
static func force_step() -> void:
	var pair: Array = _pair()
	if pair.is_empty():
		return
	var life: HouseholdLife = pair[0]
	var events: Array[Dictionary] = life.meet(String(pair[1]), String(pair[2]))
	var result: Dictionary = life.take_step(String(pair[1]), String(pair[2]), _context(), true)
	if not bool(result["ok"]):
		DebugMode.show_message(NOT_POSSIBLE % String(life.get_status(String(pair[1]), String(pair[2]), _context()).get("hint", "")))
	events.append_array(result["events"])
	_finish(life, events)


## The selected resident marries their partner (or the selected other
## person, who moves in first): the wedding moment plays in the city.
static func wedding_now() -> void:
	var life: HouseholdLife = _life()
	var resident: Resident = _selected_resident(life)
	if resident == null:
		DebugMode.show_message(NO_RESIDENT)
		return
	var partner_id: String = life.household.get_partner_id(resident.id, life.relationships.get_stage_ids(), life.relationships.dating_stage)
	if partner_id.is_empty():
		var other: Resident = _selected_other(life)
		if other == null:
			DebugMode.show_message(NO_OTHER)
			return
		partner_id = other.id
	var events: Array[Dictionary] = life.meet(resident.id, partner_id)
	var stages: Array[String] = life.relationships.get_stage_ids()
	var married_index: int = stages.size() - 1
	if life.relationships.get_stage_index(life.household.get_stage(resident.id, partner_id)) < married_index - 1:
		events.append_array(life.set_relationship_stage(resident.id, partner_id, stages[married_index - 1], true))
	var result: Dictionary = life.take_step(resident.id, partner_id, _context(), true)
	events.append_array(result["events"])
	_finish(life, events)


## Every neighbour leaves and a fresh set arrives.
static func new_neighbours() -> void:
	var life: HouseholdLife = _life()
	for neighbour: Resident in life.household.neighbours.duplicate():
		life.household.remove_neighbour(neighbour.id)
	life.top_up_neighbours(_social_places())
	_other_id = ""
	_finish(life, [])


static func _pair() -> Array:
	var life: HouseholdLife = _life()
	var resident: Resident = _selected_resident(life)
	var other: Resident = _selected_other(life)
	if resident == null or other == null:
		DebugMode.show_message(NO_OTHER)
		return []
	return [life, resident.id, other.id]


# --- Needs ------------------------------------------------------------------------------

## Sets every need of every resident to [param value].
static func set_all_needs(value: float) -> void:
	for need: String in NeedsLogic.from_game_data().get_need_ids():
		set_need(need, value)


## Sets [param need] to [param value] for every resident.
static func set_need(need: String, value: float) -> void:
	var life: HouseholdLife = _life()
	for member: Resident in life.household.members:
		member.needs[need] = clampf(value, NEED_MIN, NEED_MAX)
	_save(life)


## The household's average of [param need] (0 with nobody).
static func average_need(need: String) -> float:
	var members: Array[Resident] = _life().household.members
	if members.is_empty():
		return 0.0
	var total: float = 0.0
	for member: Resident in members:
		total += float(member.needs.get(need, 0.0))
	return total / members.size()


## Puts every resident back at the family house at once (city only).
static func send_everyone_home() -> void:
	var controller: FamilyController = _find_controller()
	if controller == null:
		DebugMode.show_message(NOT_IN_CITY)
		return
	for member: Resident in controller.get_members():
		var actor: MemberActor = controller.get_actor(member.id)
		if actor != null:
			actor.reset_to_home()
	DebugMode.show_message(SENT_HOME)


# --- Where the household lives ----------------------------------------------------------

## The live household in the city, or the saved one elsewhere.
static func _life() -> HouseholdLife:
	var controller: FamilyController = _find_controller()
	if controller != null:
		return controller.get_life()
	var logic: NeedsLogic = NeedsLogic.from_game_data()
	return HouseholdLife.new(Household.from_game_state(logic), logic, GameData.get_table(Resident.FAMILY_TABLE), HomeStore.get_comfort_labels())


static func _context() -> LifeContext:
	var controller: FamilyController = _find_controller()
	return controller.get_context() if controller != null else LifeContext.new()


static func _social_places() -> int:
	var controller: FamilyController = _find_controller()
	return controller.get_context().social_places if controller != null else 1


## Shows [param events] (city) or saves them (elsewhere).
static func _finish(life: HouseholdLife, events: Array[Dictionary]) -> void:
	var controller: FamilyController = _find_controller()
	if controller != null:
		controller.apply_events(events)
	else:
		life.household.save_to_game_state()
		DebugMode.show_message(SAVED_OUTSIDE)
		return
	DebugMode.show_message(DONE)


static func _save(life: HouseholdLife) -> void:
	var controller: FamilyController = _find_controller()
	if controller != null:
		controller.save_now()
	else:
		life.household.save_to_game_state()


static func _find_controller() -> FamilyController:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null or tree.current_scene == null:
		return null
	return tree.current_scene.get_node_or_null(CONTROLLER_NODE) as FamilyController
