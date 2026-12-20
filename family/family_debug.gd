## Debug-panel controls for the family (tab "Family"), registered through
## DebugMode's registry - see docs/ARCHITECTURE.md "Debug mode".
##
## Deliberately light and built only on the family's public API, so the
## family rework can replace this file wholesale: set every need high or
## low, set one need for everyone, and send everyone home.
##
## In the city the live [FamilyController] (node "Family") is changed and
## saved at once. Elsewhere (home, menus, mini-games) the saved family in
## GameState is changed; the city picks it up when it opens.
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

const ALL_MAX_TEXT: String = "All needs full"
const ALL_LOW_TEXT: String = "All needs low (%d)"
const ALL_ZERO_TEXT: String = "All needs empty"
const NEED_SLIDER_TEXT: String = "%s (everyone)"
const HOME_TEXT: String = "Everyone home now (city only)"
const NOT_IN_CITY: String = "Open the city to send everyone home"
const SENT_HOME: String = "Everyone is home"


## Registers the tab (called by DebugMode when debug mode first turns on).
static func register_debug_controls() -> void:
	DebugMode.register_section(TITLE, Callable(), ORDER)
	DebugMode.register_action(TITLE, ALL_MAX_TEXT, set_all_needs.bind(NEED_MAX))
	DebugMode.register_action(TITLE, ALL_LOW_TEXT % roundi(NEED_LOW), set_all_needs.bind(NEED_LOW))
	DebugMode.register_action(TITLE, ALL_ZERO_TEXT, set_all_needs.bind(NEED_MIN))
	DebugMode.register_action(TITLE, HOME_TEXT, send_everyone_home)
	var logic: NeedsLogic = NeedsLogic.from_game_data()
	for need: String in logic.get_need_ids():
		DebugMode.register_slider(TITLE, NEED_SLIDER_TEXT % logic.get_need_name(need), NEED_MIN, NEED_MAX, 1.0,
			average_need.bind(need), func(value: float) -> void: set_need(need, value))


## Sets every need of every member to [param value].
static func set_all_needs(value: float) -> void:
	for need: String in NeedsLogic.from_game_data().get_need_ids():
		set_need(need, value)


## Sets [param need] to [param value] for every member.
static func set_need(need: String, value: float) -> void:
	value = clampf(value, NEED_MIN, NEED_MAX)
	var controller: FamilyController = _find_controller()
	if controller != null:
		for member: FamilyMember in controller.get_members():
			member.needs[need] = value
		controller.save_now()
		return
	var family: Array[Dictionary] = []
	for entry: Dictionary in GameState.family:
		var copy: Dictionary = entry.duplicate(true)
		var needs: Dictionary = copy.get("needs", {})
		needs[need] = value
		copy["needs"] = needs
		family.append(copy)
	GameState.set_family(family)


## The family's average of [param need] (0 with nobody).
static func average_need(need: String) -> float:
	var values: Array[float] = []
	var controller: FamilyController = _find_controller()
	if controller != null:
		for member: FamilyMember in controller.get_members():
			values.append(float(member.needs.get(need, 0.0)))
	else:
		for entry: Dictionary in GameState.family:
			values.append(float(Dictionary(entry.get("needs", {})).get(need, 0.0)))
	if values.is_empty():
		return 0.0
	var total: float = 0.0
	for value: float in values:
		total += value
	return total / values.size()


## Puts every member back at the family house at once (city only).
static func send_everyone_home() -> void:
	var controller: FamilyController = _find_controller()
	if controller == null:
		DebugMode.show_message(NOT_IN_CITY)
		return
	for member: FamilyMember in controller.get_members():
		var actor: MemberActor = controller.get_actor(member.id)
		if actor != null:
			actor.reset_to_home()
	DebugMode.show_message(SENT_HOME)


static func _find_controller() -> FamilyController:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null or tree.current_scene == null:
		return null
	return tree.current_scene.get_node_or_null(CONTROLLER_NODE) as FamilyController
