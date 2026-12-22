## Shared pause button and pause menu for every mini-game.
##
## A round "pause" button sits in the top-right corner. Pressing it (or
## Escape / the Android back button) pauses the scene tree and shows Resume /
## Quit. This control keeps processing while paused; the mini-game under it
## stops automatically because it inherits the tree's pause state.
class_name MinigamePauseMenu
extends Control

## The player chose to leave the round without finishing it.
signal quit_requested

## Distance of the pause button from the screen corner.
const CORNER_MARGIN: float = 12.0

## Size of the square pause button (comfortably above the 48 px touch minimum).
const PAUSE_BUTTON_SIZE: Vector2 = Vector2(44, 44)

## Darkening drawn behind the menu.
const BACKDROP_COLOUR: Color = Color(0, 0, 0, 0.5)

## Minimum width of the menu panel.
const PANEL_MIN_WIDTH: float = 300.0

## Vertical gap between menu rows.
const ROW_SPACING: int = 10

## When false the pause button is hidden (e.g. while the results panel shows).
var pause_button_visible: bool = true:
	set(value):
		pause_button_visible = value
		if _pause_button != null:
			_pause_button.visible = value

var _pause_button: Button
var _menu: Control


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
	_pause_button = Button.new()
	_pause_button.icon = UiIcons.get_icon("pause")
	_pause_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Hud.style_system_button(_pause_button)
	_pause_button.tooltip_text = "Pause"
	_pause_button.custom_minimum_size = PAUSE_BUTTON_SIZE
	# Anchor to the top-right corner so it stays put on any aspect ratio.
	_pause_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_pause_button.offset_left = -PAUSE_BUTTON_SIZE.x - CORNER_MARGIN
	_pause_button.offset_right = -CORNER_MARGIN
	_pause_button.offset_top = CORNER_MARGIN
	_pause_button.offset_bottom = CORNER_MARGIN + PAUSE_BUTTON_SIZE.y
	_pause_button.pressed.connect(set_paused.bind(true))
	add_child(_pause_button)


func _build_menu() -> void:
	_menu = Control.new()
	_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu.mouse_filter = Control.MOUSE_FILTER_STOP
	_menu.hide()
	add_child(_menu)

	var backdrop: ColorRect = ColorRect.new()
	backdrop.color = BACKDROP_COLOUR
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu.add_child(backdrop)

	var centre: CenterContainer = CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu.add_child(centre)

	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size.x = PANEL_MIN_WIDTH
	centre.add_child(panel)

	var rows: VBoxContainer = VBoxContainer.new()
	rows.add_theme_constant_override("separation", ROW_SPACING)
	panel.add_child(rows)

	var title: Label = Label.new()
	title.text = "Paused"
	title.theme_type_variation = &"HeaderLarge"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(title)

	var resume_button: Button = Button.new()
	resume_button.text = "Resume"
	resume_button.pressed.connect(set_paused.bind(false))
	rows.add_child(resume_button)

	var quit_button: Button = Button.new()
	quit_button.text = "Quit round (no rewards)"
	quit_button.pressed.connect(_on_quit_pressed)
	rows.add_child(quit_button)


func _on_quit_pressed() -> void:
	set_paused(false)
	quit_requested.emit()
