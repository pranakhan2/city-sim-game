## The settings screen: sound volumes, interface size, camera preferences, the household's
## "Pause aging" option and resetting the save.
##
## A [PaperDialog] the main menu shows. Camera options are stored through [GameSettings] and apply the
## next time a city or home scene opens. "Reset save" asks for
## confirmation, then starts a brand-new game (SaveManager), leaving the
## device preferences alone. The Music and Sound sliders apply immediately
## through AudioManager (and are saved by [GameSettings]).
class_name SettingsPanel
extends Control

## The save was reset to a new game (the menu may want to refresh).
signal save_reset
## The panel was closed.
signal closed

## Width of the content, and of the words and values beside the sliders (points).
const WIDTH: float = 330.0
const NAME_WIDTH: float = 74.0
const VALUE_WIDTH: float = 44.0

## Slider step for the rotate sensitivity.
const SENSITIVITY_STEP: float = 0.05
## Slider step for the volume sliders (0..1).
const VOLUME_STEP: float = 0.05

## Player-facing text.
const TITLE_TEXT: String = "Settings"
const SOUND_HEADING: String = "Sound"
const PERCENT_TEXT: String = "%d%%"
const MUSIC_TEXT: String = "Music"
const SFX_TEXT: String = "Effects"
## Shown on phones, tablets and the web, where a muted device is the most
## common reason for "no sound".
const NO_SOUND_HINT: String = "No sound? Check your device isn't on silent and its volume is up."
const NO_SOUND_HINT_FEATURES: PackedStringArray = ["web", "mobile"]
const CAMERA_HEADING: String = "Camera"
const SENSITIVITY_TEXT: String = "Rotation"
const INVERT_TEXT: String = "Invert rotation"
const DISPLAY_HEADING: String = "Interface size"
const SMALLER_TEXT: String = "Smaller"
const LARGER_TEXT: String = "Larger"
const RECOMMENDED_TEXT: String = "%s (best fit)"
const FAMILY_HEADING: String = "Residents"
const PAUSE_AGING_TEXT: String = "Pause aging"
const PAUSE_AGING_HINT: String = "Nobody grows older while this is on."
const SAVE_HEADING: String = "Saved game"
const RESET_TEXT: String = "Reset save..."
const RESET_DONE_TEXT: String = "Your town has been reset."
const CLOSE_TEXT: String = "Done"
const DIALOG_TITLE: String = "Reset your saved game?"
const DIALOG_TEXT: String = "Your town, residents, home and resources will be replaced by a brand-new game. This can't be undone."
const DIALOG_OK: String = "Reset"
const DIALOG_CANCEL: String = "Keep my town"

## Each slider with the label showing its value.
var _values: Dictionary[HSlider, Label] = {}
var _music_slider: HSlider
var _sfx_slider: HSlider
var _sensitivity_slider: HSlider
var _invert_check: CheckButton
var _pause_aging_check: CheckButton
var _status_label: Label
var _size_label: Label
var _smaller_button: Button
var _larger_button: Button
var _confirm_dialog: ConfirmDialog
var _dialog: PaperDialog


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dialog = PaperDialog.new(TITLE_TEXT, WIDTH)
	add_child(_dialog)
	var rows: VBoxContainer = _dialog.body
	_build_sound_section(rows)
	_build_display_section(rows)
	_build_camera_section(rows)
	_build_family_section(rows)
	_build_save_section(rows)
	# In the footer, so it is always in reach.
	var close_button: Button = UiKit.button(CLOSE_TEXT, &"AccentButton")
	close_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	close_button.pressed.connect(close)
	_dialog.footer.add_child(close_button)
	_confirm_dialog = ConfirmDialog.new(DIALOG_TITLE, DIALOG_TEXT, DIALOG_OK, DIALOG_CANCEL)
	_confirm_dialog.confirmed.connect(_reset_save)
	add_child(_confirm_dialog)
	hide()


## Shows the panel with the current values.
func open() -> void:
	AudioManager.play("panel_open")
	_set_slider(_music_slider, GameSettings.get_music_volume())
	_set_slider(_sfx_slider, GameSettings.get_sfx_volume())
	_set_slider(_sensitivity_slider, GameSettings.get_rotate_sensitivity())
	_invert_check.set_pressed_no_signal(GameSettings.get_invert_rotation())
	_pause_aging_check.set_pressed_no_signal(GameSettings.is_aging_paused())
	_refresh_size_row()
	_status_label.hide()
	_dialog.scroll_to_top()
	show()


## Hides the panel and emits [signal closed].
func close() -> void:
	if visible:
		hide()
		closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func _build_sound_section(rows: VBoxContainer) -> void:
	rows.add_child(UiKit.section(SOUND_HEADING, "speaker"))
	_music_slider = _add_slider(rows, MUSIC_TEXT, 0.0, 1.0, VOLUME_STEP, AudioManager.set_music_volume)
	_sfx_slider = _add_slider(rows, SFX_TEXT, 0.0, 1.0, VOLUME_STEP, AudioManager.set_sfx_volume)
	# A sample tap when the player lets go, so they hear the new level.
	_sfx_slider.drag_ended.connect(func(_changed: bool) -> void: AudioManager.play("ui_tap"))
	for feature: String in NO_SOUND_HINT_FEATURES:
		if OS.has_feature(feature):
			rows.add_child(UiKit.paragraph(NO_SOUND_HINT, &"Caption"))
			break


## A row with a name, a slider and its value in percent.
func _add_slider(rows: VBoxContainer, text: String, from: float, to: float, step: float, on_changed: Callable) -> HSlider:
	var row: HBoxContainer = UiKit.row()
	rows.add_child(row)
	var name_label: Label = UiKit.label(text)
	name_label.custom_minimum_size.x = UiStyle.px(NAME_WIDTH)
	row.add_child(name_label)
	var slider: HSlider = HSlider.new()
	slider.min_value = from
	slider.max_value = to
	slider.step = step
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size.y = UiStyle.touch()
	row.add_child(slider)
	var value_label: Label = UiKit.label("", &"Strong")
	value_label.custom_minimum_size.x = UiStyle.px(VALUE_WIDTH)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value_label)
	_values[slider] = value_label
	slider.value_changed.connect(func(value: float) -> void:
		on_changed.call(value)
		_show_value(slider))
	return slider


func _set_slider(slider: HSlider, value: float) -> void:
	slider.set_value_no_signal(value)
	_show_value(slider)


func _show_value(slider: HSlider) -> void:
	_values[slider].text = PERCENT_TEXT % roundi(slider.value * 100.0)


## Smaller / Larger buttons either side of the current size. A stepper, not
## a slider: the whole screen changes scale at each step, which would pull a
## slider out from under the finger.
func _build_display_section(rows: VBoxContainer) -> void:
	rows.add_child(UiKit.section(DISPLAY_HEADING, "size"))
	var row: HBoxContainer = UiKit.row()
	rows.add_child(row)
	_smaller_button = _add_size_button(row, "minus", SMALLER_TEXT, -1)
	_size_label = UiKit.ellipsis("", &"Strong")
	_size_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(_size_label)
	_larger_button = _add_size_button(row, "plus", LARGER_TEXT, 1)


func _add_size_button(row: Control, icon_name: String, tooltip: String, direction: int) -> Button:
	var button: Button = UiKit.icon_button(icon_name, tooltip, &"Button")
	button.pressed.connect(_step_interface_size.bind(direction))
	row.add_child(button)
	return button


func _step_interface_size(direction: int) -> void:
	UiScale.set_interface_size(UiScale.get_next_size(direction))
	_refresh_size_row()


## Shows the current size; a button is off when that way changes nothing
## (on phones the largest and smallest steps hit the readability limits).
func _refresh_size_row() -> void:
	var index: int = UiScale.get_interface_size()
	var size_name: String = UiScaleRules.SIZE_NAMES[index]
	_size_label.text = RECOMMENDED_TEXT % size_name if index == UiScaleRules.RECOMMENDED_SIZE else size_name
	_smaller_button.disabled = UiScale.get_next_size(-1) == index
	_larger_button.disabled = UiScale.get_next_size(1) == index


func _build_camera_section(rows: VBoxContainer) -> void:
	rows.add_child(UiKit.section(CAMERA_HEADING, "camera"))
	_sensitivity_slider = _add_slider(rows, SENSITIVITY_TEXT, GameSettings.MIN_ROTATE_SENSITIVITY,
		GameSettings.MAX_ROTATE_SENSITIVITY, SENSITIVITY_STEP, GameSettings.set_rotate_sensitivity)
	_invert_check = _add_switch(rows, INVERT_TEXT, GameSettings.set_invert_rotation)


func _build_family_section(rows: VBoxContainer) -> void:
	rows.add_child(UiKit.section(FAMILY_HEADING, "people"))
	_pause_aging_check = _add_switch(rows, PAUSE_AGING_TEXT, GameSettings.set_aging_paused)
	rows.add_child(UiKit.paragraph(PAUSE_AGING_HINT, &"Caption"))


func _add_switch(rows: VBoxContainer, text: String, on_toggled: Callable) -> CheckButton:
	var made: CheckButton = CheckButton.new()
	made.text = text
	made.toggled.connect(on_toggled)
	rows.add_child(made)
	return made


func _build_save_section(rows: VBoxContainer) -> void:
	rows.add_child(UiKit.section(SAVE_HEADING, "save"))
	var reset_button: Button = UiKit.button(RESET_TEXT, &"DangerButton")
	reset_button.pressed.connect(func() -> void: _confirm_dialog.open())
	rows.add_child(reset_button)
	_status_label = UiKit.paragraph(RESET_DONE_TEXT, &"Caption")
	_status_label.hide()
	rows.add_child(_status_label)


func _reset_save() -> void:
	SaveManager.start_new_game()
	_status_label.show()
	save_reset.emit()
