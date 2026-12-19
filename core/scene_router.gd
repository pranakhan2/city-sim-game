## Switches between menus, the city, the home interior and mini-games with a fade (autoload "SceneRouter").
##
## Everything that changes the top-level scene goes through here so
## transitions look the same everywhere and the router can remember where to
## return after a mini-game. Listens to [signal EventBus.minigame_requested].
##
## It also keeps UI the same physical size in portrait and landscape: the
## project's base size is 1280x720 (landscape); when the window is taller
## than wide, the base size is swapped to 720x1280 so a phone held upright
## does not shrink every button below the 48 px touch minimum.
extends Node

## Emitted after a new scene has been made current (fade-in still running).
signal scene_changed(scene_path: String)

## Main menu scene.
const MAIN_MENU_SCENE: String = "res://ui/main_menu/main_menu.tscn"

## City view scene.
const CITY_SCENE: String = "res://city/city.tscn"

## Home interior scene (the family house, decorated with furniture).
const HOME_SCENE: String = "res://home/home.tscn"

## Seconds for each half (out / in) of the fade.
const FADE_SECONDS: float = 0.25

## Draw the fade above every other CanvasLayer.
const FADE_LAYER: int = 100

## Colour the screen fades through.
const FADE_COLOUR: Color = Color(0.08, 0.09, 0.12)

## Id of the mini-game currently opened through the router ("" if none).
var current_minigame_id: String = ""

## Hand-over data for the scene being opened (e.g. which family members
## are at home, for the home interior). Set by [method go_to_home]; empty
## after any other navigation. The opened scene reads it in its _ready.
var scene_context: Dictionary = {}

## Scene to return to when the current mini-game ends ("" if none).
var _return_scene: String = ""

## Landscape base resolution from Project Settings (display/window/size).
var _landscape_base_size: Vector2i

var _fade_rect: ColorRect
var _is_transitioning: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_fade_overlay()
	EventBus.minigame_requested.connect(start_minigame)
	_landscape_base_size = Vector2i(
		ProjectSettings.get_setting("display/window/size/viewport_width"),
		ProjectSettings.get_setting("display/window/size/viewport_height"))
	get_tree().root.size_changed.connect(_adapt_to_orientation)
	_adapt_to_orientation()


# --- Navigation --------------------------------------------------------------

## Fades to [param scene_path]. Ignored while another transition is running.
func go_to_scene(scene_path: String) -> void:
	if _is_transitioning:
		return
	_is_transitioning = true
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	await _fade_to(1.0)
	get_tree().paused = false
	var error: Error = get_tree().change_scene_to_file(scene_path)
	if error != OK:
		push_error("SceneRouter: could not open %s (%s)" % [scene_path, error_string(error)])
	else:
		scene_changed.emit(scene_path)
	await _fade_to(0.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_is_transitioning = false


## Opens the main menu.
func go_to_main_menu() -> void:
	# Checked before clearing anything, so a double tap during the fade
	# cannot wipe the context of the transition already under way.
	if _is_transitioning:
		return
	_clear_minigame_context()
	scene_context = {}
	go_to_scene(MAIN_MENU_SCENE)


## Opens the city view (also the way back from the home interior).
func go_to_city() -> void:
	if _is_transitioning:
		return
	_clear_minigame_context()
	scene_context = {}
	go_to_scene(CITY_SCENE)


## Opens the home interior. [param context] is handed to it as
## [member scene_context] (the home reads "present_member_ids").
## Its "Back to city" button returns with [method go_to_city].
func go_to_home(context: Dictionary = {}) -> void:
	if _is_transitioning:
		return
	_clear_minigame_context()
	scene_context = context.duplicate(true)
	go_to_scene(HOME_SCENE)


## Opens a mini-game registered in data/minigames.json. Returns false (and
## does nothing) if it is unknown or needs the full game the player lacks.
## After the round, [method return_from_minigame] goes back to the current scene.
func start_minigame(minigame_id: String) -> bool:
	var definition: Dictionary = GameData.get_minigame(minigame_id)
	if definition.is_empty():
		push_error("SceneRouter: unknown mini-game '%s'" % minigame_id)
		return false
	if bool(definition.get("requires_full_game", false)) and not GameState.full_game_unlocked:
		return false
	open_minigame_scene(String(definition.get("scene", "")), minigame_id)
	return true


## Opens any mini-game scene directly, bypassing the registry (useful for
## prototypes and debug buttons). Remembers the current scene to return to.
func open_minigame_scene(scene_path: String, minigame_id: String) -> void:
	if _is_transitioning:
		return
	var current_scene: Node = get_tree().current_scene
	_return_scene = current_scene.scene_file_path if current_scene != null else CITY_SCENE
	current_minigame_id = minigame_id
	go_to_scene(scene_path)


## True while a fade between scenes is running (new navigation is ignored).
func is_transitioning() -> bool:
	return _is_transitioning


## True while a mini-game opened through the router is running. A mini-game
## scene run directly from the editor sees false here.
func is_routed_minigame_active() -> bool:
	return not _return_scene.is_empty()


## Leaves the current mini-game and returns to the scene that opened it
## (the city if the mini-game was not opened through the router).
func return_from_minigame() -> void:
	if _is_transitioning:
		return
	var destination: String = _return_scene if not _return_scene.is_empty() else CITY_SCENE
	_clear_minigame_context()
	go_to_scene(destination)


## Saves and quits the application. Use this instead of get_tree().quit()
## so progress is never lost.
func quit_game() -> void:
	SaveManager.save_game()
	get_tree().quit()


# --- Internals ---------------------------------------------------------------

## Swaps the stretch base size between landscape and portrait to match the window.
func _adapt_to_orientation() -> void:
	var window_size: Vector2i = get_tree().root.size
	var is_portrait: bool = window_size.y > window_size.x
	var base: Vector2i = _landscape_base_size
	get_tree().root.content_scale_size = Vector2i(base.y, base.x) if is_portrait else base


func _clear_minigame_context() -> void:
	_return_scene = ""
	current_minigame_id = ""


func _build_fade_overlay() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = FADE_LAYER
	add_child(layer)
	_fade_rect = ColorRect.new()
	_fade_rect.color = FADE_COLOUR
	_fade_rect.modulate.a = 0.0
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_fade_rect)


func _fade_to(alpha: float) -> void:
	var tween: Tween = create_tween()
	tween.tween_property(_fade_rect, "modulate:a", alpha, FADE_SECONDS)
	await tween.finished
