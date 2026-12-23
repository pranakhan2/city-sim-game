## Shared pause button and pause menu for every mini-game.
##
## A pause button sits in the top-right corner. Pressing it (or
## Escape / the Android back button) pauses the scene tree and shows Resume /
## Quit. This control keeps processing while paused; the mini-game under it
## stops automatically because it inherits the tree's pause state.
class_name MinigamePauseMenu
extends Control

## The player chose to leave the round without finishing it.
signal quit_requested

## Width of the menu (points).
const MENU_WIDTH: float = 250.0

## When false the pause button is hidden (e.g. while the results panel shows).
var pause_button_visible: bool = true:
	set(value):
		pause_button_visible = value
		if _pause_button != null:
			_pause_button.visible = value

var _pause_button: Button
var _menu: PaperDialog


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	# Let clicks through to the game except on our own buttons/menu.
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_pause_button()
	_build_menu()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") and pause_button_visible:
		set_paused(not is_paused())
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	# Auto-pause when a phone app is backgrounded so the round is not lost.
	if what == NOTIFICATION_APPLICATION_PAUSED and pause_button_visible:
		set_paused(true)


## True while the menu is open and the round is paused.
func is_paused() -> bool:
	return _menu.visible


## Opens (true) or closes (false) the pause menu, pausing the tree to match.
func set_paused(paused: bool) -> void:
	_menu.visible = paused
	get_tree().paused = paused
	if paused: AudioManager.play("panel_open")


func _build_pause_button() -> void:
	_pause_button = UiKit.icon_button("pause", "Pause", &"TileButton")
	# Anchored to the top-right corner so it stays put on any aspect ratio.
	var margin: float = UiStyle.px(UiStyle.SCREEN_MARGIN)
	_pause_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_pause_button.offset_left = -UiStyle.touch() - margin
	_pause_button.offset_right = -margin
	_pause_button.offset_top = margin
	_pause_button.offset_bottom = margin + UiStyle.touch()
	_pause_button.pressed.connect(set_paused.bind(true))
	add_child(_pause_button)


func _build_menu() -> void:
	_menu = PaperDialog.new("Paused", MENU_WIDTH)
	_menu.mouse_filter = Control.MOUSE_FILTER_STOP
	_menu.hide()
	add_child(_menu)
	var resume_button: Button = UiKit.action_button("Resume", "play", &"PlayButton")
	resume_button.pressed.connect(set_paused.bind(false))
	_menu.body.add_child(resume_button)
	var quit_button: Button = UiKit.button("Quit round (no rewards)", &"DangerButton")
	quit_button.pressed.connect(_on_quit_pressed)
	_menu.body.add_child(quit_button)


func _on_quit_pressed() -> void:
	set_paused(false)
	quit_requested.emit()
