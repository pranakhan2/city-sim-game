## The first-time guide's progress (autoload "Onboarding").
##
## Walks a new player through the steps in data/onboarding.json - a welcome
## from the newcomer resident, then small goals (lay a road, build the
## café, play its mini-game, check their needs, visit the home, meet a
## neighbour). Each goal completes
## on a real game event heard on [EventBus], and pays a small reward through [code]Economy[/code].
##
## It is an autoload because those events happen in different scenes: the
## mini-game step finishes inside the mini-game, the home step in the home
## ([signal EventBus.home_entered]).
## It draws nothing itself: [OnboardingHint] (added by the city and home
## scenes) shows the current step and listens to [signal changed].
##
## Progress is saved in GameState system data "onboarding":
## [code]{"step": int, "finished": bool, "skipped": bool}[/code]. Once
## finished or skipped the guide never comes back for that save. Saves made
## before the guide existed (no section, but xp earned) count as finished.
extends Node

## The current step changed, the guide finished or was skipped, or a game
## was loaded. UI should redraw from [method get_current_step].
signal changed

## [param step] (the data entry) was completed and [param reward] granted.
signal step_completed(step: Dictionary, reward: Dictionary)

## GameState system data key.
const SYSTEM_KEY: String = "onboarding"

## data/onboarding.json table name.
const TABLE: String = "onboarding"

## Step completion events (the "event" field of a step).
const EVENT_BUILDING_PLACED: String = "building_placed"
const EVENT_MINIGAME_FINISHED: String = "minigame_finished"
const EVENT_FAMILY_VIEWED: String = "family_viewed"
const EVENT_HOME_ENTERED: String = "home_entered"
const EVENT_RESIDENT_MET: String = "resident_met"

## How the family's names are joined for "{names}".
const NAME_SEPARATOR: String = ", "
const LAST_NAME_SEPARATOR: String = " and "

var _steps: Array[Dictionary] = []
var _step_index: int = 0
var _finished: bool = false
var _skipped: bool = false

## Set when a step completes; the hint UI shows it once (it may not have
## been on screen at the time, e.g. during a mini-game).
var _pending_celebration: Dictionary = {}


func _ready() -> void:
	for step: Variant in GameData.get_table(TABLE).get("steps", []):
		if step is Dictionary:
			_steps.append(step)
	_reload()
	EventBus.game_loaded.connect(_reload)
	EventBus.building_placed.connect(_on_building_placed)
	EventBus.minigame_finished.connect(_on_minigame_finished)
	EventBus.family_viewed.connect(_on_family_viewed.unbind(1))
	EventBus.home_entered.connect(_on_home_entered)
	EventBus.resident_met.connect(_on_resident_met.unbind(2))


# --- Public API --------------------------------------------------------------

## True while the guide is running (not finished, not skipped).
func is_active() -> bool:
	return not _finished and not _skipped and _step_index < _steps.size()


## True once the guide ended, by completing it or by skipping.
func is_over() -> bool:
	return not is_active()


## The current step's data with its texts filled in ({surname} etc.), or
## {} when the guide is over. Keys: id, title, text, speaker, button,
## highlight, reward (see data/onboarding.json).
func get_current_step() -> Dictionary:
	if not is_active():
		return {}
	var step: Dictionary = _steps[_step_index].duplicate(true)
	step["title"] = fill_family_fields(String(step.get("title", "")))
	step["text"] = fill_family_fields(String(step.get("text", "")))
	return step


## 0-based number of the current step (for a "2 / 6" counter).
func get_step_number() -> int:
	return _step_index


## How many steps the guide has.
func get_step_count() -> int:
	return _steps.size()


## The step's own button was pressed (the welcome's "Let's go!").
func press_step_button() -> void:
	var step: Dictionary = get_current_step()
	if not step.is_empty() and step.has("button"):
		_complete_current_step()


## Ends the guide for good (the player chose Skip).
func skip() -> void:
	if not is_active():
		return
	_skipped = true
	_pending_celebration = {}
	_save()
	changed.emit()


## Returns, and forgets, the last completed step's celebration:
## [code]{"title", "reward", "finished": bool, "finish_text"}[/code] or {}.
func consume_pending_celebration() -> Dictionary:
	var celebration: Dictionary = _pending_celebration
	_pending_celebration = {}
	return celebration


## The "next goal" texts from data/onboarding.json (key -> template).
func get_next_goal_texts() -> Dictionary:
	return GameData.get_table(TABLE).get("next_goals", {})


## Replaces {surname}, {names} and {first_name} with the household's
## (first name = the lead resident's). Read from GameState each time, so
## it follows the household as it changes.
static func fill_family_fields(text: String) -> String:
	if not text.contains("{"):
		return text
	var household: Household = Household.from_game_state(null)
	var names: PackedStringArray = []
	for member: Resident in household.members:
		names.append(member.first_name)
	var lead: Resident = get_lead_resident()
	return text.format({
		"surname": household.surname,
		"names": join_names(names),
		"first_name": lead.first_name if lead != null else "",
	})


## The household's lead grown-up as saved in GameState (null before the
## first resident arrives). A fresh copy: read it, don't change it.
static func get_lead_resident() -> Resident:
	var table: Dictionary = GameData.get_table(Resident.FAMILY_TABLE)
	return Household.from_game_state(null).get_lead(LifeStages.new(table))


## "Ada, Rowan and Pip".
static func join_names(names: PackedStringArray) -> String:
	if names.size() <= 1:
		return "".join(names)
	return NAME_SEPARATOR.join(names.slice(0, names.size() - 1)) + LAST_NAME_SEPARATOR + names[names.size() - 1]


# --- Event handling ----------------------------------------------------------

func _on_building_placed(building_id: String, _cell: Vector2i) -> void:
	var step: Dictionary = _current_raw_step()
	if step.get("event") == EVENT_BUILDING_PLACED and step.get("building") == building_id:
		_complete_current_step()


func _on_minigame_finished(minigame_id: String, _result: MinigameResult) -> void:
	var step: Dictionary = _current_raw_step()
	if step.get("event") == EVENT_MINIGAME_FINISHED and String(step.get("minigame", minigame_id)) == minigame_id:
		_complete_current_step()


func _on_family_viewed() -> void:
	if _current_raw_step().get("event") == EVENT_FAMILY_VIEWED:
		_complete_current_step()


func _on_home_entered() -> void:
	if _current_raw_step().get("event") == EVENT_HOME_ENTERED:
		_complete_current_step()


func _on_resident_met() -> void:
	if _current_raw_step().get("event") == EVENT_RESIDENT_MET:
		_complete_current_step()


# --- Internals ---------------------------------------------------------------

func _current_raw_step() -> Dictionary:
	return _steps[_step_index] if is_active() else {}


func _complete_current_step() -> void:
	var step: Dictionary = _steps[_step_index]
	var reward: Dictionary = step.get("reward", {})
	Economy.grant(reward)
	_step_index += 1
	_finished = _step_index >= _steps.size()
	_pending_celebration = {
		"title": fill_family_fields(String(step.get("title", ""))),
		"reward": reward,
		"finished": _finished,
		"finish_text": fill_family_fields(String(GameData.get_table(TABLE).get("finish_text", ""))),
	}
	_save()
	step_completed.emit(step, reward)
	_skip_steps_already_done()
	changed.emit()


## A step whose building already stands (e.g. the player built the café
## before being asked) completes straight away.
func _skip_steps_already_done() -> void:
	var step: Dictionary = _current_raw_step()
	if bool(step.get("skip_if_built", false)) and _is_built(String(step.get("building", ""))):
		_complete_current_step()


static func _is_built(building_id: String) -> bool:
	for building: Dictionary in GameState.buildings:
		if building.get("id") == building_id:
			return true
	return false


func _reload() -> void:
	var saved: Dictionary = GameState.get_system_data(SYSTEM_KEY)
	_pending_celebration = {}
	if saved.is_empty():
		_step_index = 0
		_skipped = false
		# A save from before the guide existed: that player needs no tour.
		_finished = GameState.city_xp > 0
	else:
		_step_index = clampi(int(saved.get("step", 0)), 0, _steps.size())
		_finished = bool(saved.get("finished", false)) or _step_index >= _steps.size()
		_skipped = bool(saved.get("skipped", false))
	changed.emit()


func _save() -> void:
	GameState.set_system_data(SYSTEM_KEY, {
		"step": _step_index,
		"finished": _finished,
		"skipped": _skipped,
	})
