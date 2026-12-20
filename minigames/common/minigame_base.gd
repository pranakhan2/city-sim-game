## Base class for every mini-game's root node.
##
## How to make a mini-game:
## 1. Create [code]minigames/<id>/<id>.tscn[/code] with a Control root whose
##    script [code]extends MinigameBase[/code]; set [member minigame_id].
## 2. Override [method _start_game] to set up a fresh round (called for the
##    first round and every replay).
## 3. Override [method get_star_thresholds] with the scores for 1/2/3 stars.
## 4. Call [method finish] with the final score when the round ends.
## 5. Optionally override [method _stop_game] to stop timers etc.
## Keep the pure rules in a separate node-free class so they can be tested.
##
## The base adds a pause button/menu and the shared results panel on its own
## CanvasLayer. Rewards are looked up from data and paid by Economy via
## [signal EventBus.minigame_finished]; mini-games never touch GameState.
##
## Stand-alone: running the scene directly (F6) works - the round starts by
## itself, rewards are still granted, and Continue simply starts a new round.
class_name MinigameBase
extends Control

## A round began (after [method _start_game] ran).
signal round_started

## A round ended with [param result] (already granted by Economy).
signal round_finished(result: MinigameResult)

## CanvasLayer index for the pause button and results panel (above game UI).
const OVERLAY_LAYER: int = 50

## Registry id from data/minigames.json. Decides the reward profile.
## If empty, the id SceneRouter launched us with is used.
@export var minigame_id: String = ""

## Name shown on the results panel. Falls back to the registry title.
@export var display_title: String = ""

## True between the start of a round and [method finish] / quitting.
var is_round_active: bool = false

## The most recent round's result (null before the first round ends).
var last_result: MinigameResult = null

## Set once the scene has asked to go back, so a double tap on Continue or
## Quit cannot start a new round (or leave twice) while the fade runs.
var _is_leaving: bool = false

var _pause_menu: MinigamePauseMenu
var _results_panel: MinigameResultsPanel


func _notification(what: int) -> void:
	# NOTIFICATION_READY runs for every class in the hierarchy, so subclasses
	# can define their own _ready() without having to call super().
	if what == NOTIFICATION_READY:
		_setup_base()


# --- Overridable hooks -------------------------------------------------------

## Override: reset the board/timers and begin a new round.
func _start_game() -> void:
	pass


## Override: stop timers, input etc. Called when the round ends or is quit.
func _stop_game() -> void:
	pass


## Override: minimum scores for 1, 2 and 3 stars, ascending, e.g. [0, 500, 1000].
func get_star_thresholds() -> Array[int]:
	return [0, 100, 200]


## Override (optional): the round's score so far, for tools such as the
## debug panel. -1 means "not reported".
func get_current_score() -> int:
	return -1


# --- Public API --------------------------------------------------------------

## Begins a new round. Called automatically on ready and after Continue
## when running stand-alone.
func start_round() -> void:
	_results_panel.hide()
	_pause_menu.pause_button_visible = true
	is_round_active = true
	_start_game()
	round_started.emit()
	AudioManager.play("round_start")


## Ends the round with [param score]: rates it, works out rewards, announces
## it on EventBus (Economy pays out) and shows the results panel.
## Returns the result. Calling it twice in one round does nothing the second time.
func finish(score: int) -> MinigameResult:
	if not is_round_active:
		return last_result
	is_round_active = false
	_stop_game()
	var stars: int = MinigameResult.stars_for_score(score, get_star_thresholds())
	var rewards: Dictionary = Economy.calculate_minigame_reward(minigame_id, stars)
	last_result = MinigameResult.new(minigame_id, score, stars, rewards)
	EventBus.minigame_finished.emit(minigame_id, last_result)
	round_finished.emit(last_result)
	_pause_menu.pause_button_visible = false
	_results_panel.show_result(last_result, _resolved_title())
	return last_result


## Leaves the round without rewards (pause menu "Quit").
func quit_round() -> void:
	is_round_active = false
	_stop_game()
	_leave()


# --- Internals ---------------------------------------------------------------

func _setup_base() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	if minigame_id.is_empty():
		minigame_id = SceneRouter.current_minigame_id
	var overlay: CanvasLayer = CanvasLayer.new()
	overlay.layer = OVERLAY_LAYER
	add_child(overlay)
	_pause_menu = MinigamePauseMenu.new()
	_pause_menu.quit_requested.connect(quit_round)
	overlay.add_child(_pause_menu)
	_results_panel = MinigameResultsPanel.new()
	_results_panel.continue_pressed.connect(_on_continue_pressed)
	overlay.add_child(_results_panel)
	# Deferred so the subclass's own _ready has finished building its nodes.
	start_round.call_deferred()


func _on_continue_pressed() -> void:
	if _is_leaving:
		return
	if SceneRouter.is_routed_minigame_active():
		_leave()
	else:
		start_round()


func _leave() -> void:
	if _is_leaving:
		return
	if SceneRouter.is_routed_minigame_active():
		_is_leaving = true
		SceneRouter.return_from_minigame()
	else:
		# Stand-alone run with nowhere to return to: start over.
		start_round()


func _resolved_title() -> String:
	if not display_title.is_empty():
		return display_title
	return String(GameData.get_minigame(minigame_id).get("title", "Round complete"))
