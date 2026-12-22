## The settings screen: sound volumes, interface size, camera preferences, the household's
## "Pause aging" option and resetting the save.
##
## A full-screen overlay (dimmed background, centred panel) the main menu
## shows. Camera options are stored through [GameSettings] and apply the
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

## Dim colour behind the panel.
const DIM_COLOUR: Color = Color(0, 0, 0, 0.35)

## Widest the panel's content column gets, and its gap to the screen's sides.
const COLUMN_WIDTH: float = 600.0
const SIDE_MARGIN: float = 24.0

## Height of the slider rows (a comfortable target to grab).
const SLIDER_HEIGHT: float = 48.0

## Slider step for the rotate sensitivity.
const SENSITIVITY_STEP: float = 0.05
## Slider step for the volume sliders (0..1).
const VOLUME_STEP: float = 0.05
## Width of the "Music: 60%" labels, so both sliders line up.
const VOLUME_LABEL_WIDTH: float = 290.0
## Space kept free above and below the panel (plus its own padding) before
## the content starts scrolling on short (landscape phone) screens.
const SCREEN_MARGIN: float = 64.0

## Player-facing text.
const TITLE_TEXT: String = "Settings"
const SOUND_HEADING: String = "Sound"
const MUSIC_VOLUME_TEXT: String = "Music: %d%%"
const SFX_VOLUME_TEXT: String = "Sound effects: %d%%"
## Shown on phones, tablets and the web, where a muted device is the most
## common reason for "no sound".
const NO_SOUND_HINT: String = "No sound? Check your device isn't on silent and its volume is up."
const NO_SOUND_HINT_FEATURES: PackedStringArray = ["web", "mobile"]
const CAMERA_HEADING: String = "Camera"
const SENSITIVITY_TEXT: String = "Rotate speed: %d%%"
const INVERT_TEXT: String = "Invert camera rotation"
const DISPLAY_HEADING: String = "Interface size"
const SMALLER_TEXT: String = "Smaller"
const LARGER_TEXT: String = "Larger"
const RECOMMENDED_TEXT: String = "%s (recommended)"
const FAMILY_HEADING: String = "Residents"
const PAUSE_AGING_TEXT: String = "Pause aging (nobody grows older)"
const SAVE_HEADING: String = "Saved game"
const RESET_TEXT: String = "Reset save..."
const RESET_DONE_TEXT: String = "Your town has been reset."
const CLOSE_TEXT: String = "Close"
const DIALOG_TITLE: String = "Reset your saved game?"
const DIALOG_TEXT: String = "Your town, residents, home and resources will be\nreplaced by a brand-new game. This can't be undone."
const DIALOG_OK: String = "Reset"
const DIALOG_CANCEL: String = "Keep my town"

var _music_slider: HSlider
var _music_label: Label
var _sfx_slider: HSlider
var _sfx_label: Label
var _sensitivity_slider: HSlider
var _sensitivity_label: Label
var _invert_check: CheckButton
var _pause_aging_check: CheckButton
var _status_label: Label
var _layout: VBoxContainer
var _close_button: Button
var _size_label: Label
var _smaller_button: Button
var _larger_button: Button
var _confirm_dialog: ConfirmationDialog
## Holds the rows so the panel scrolls when the screen is too short for it.
var _scroll: ScrollContainer
var _rows: VBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim: ColorRect = ColorRect.new()
	dim.color = DIM_COLOUR
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var centre: CenterContainer = CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	var panel: PanelContainer = PanelContainer.new()
	centre.add_child(panel)
	var rows: VBoxContainer = VBoxContainer.new()
	_rows = rows
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# Close stays below the scroll area, so it is always in reach.
	_layout = VBoxContainer.new()
	panel.add_child(_layout)
	_layout.add_child(_scroll)
	_scroll.add_child(rows)
	get_viewport().size_changed.connect(_fit_to_screen)
	_add_label(rows, TITLE_TEXT, &"HeaderMedium").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_build_sound_section(rows)
	_build_display_section(rows)
	_build_camera_section(rows)
	_build_family_section(rows)
	_build_save_section(rows)
	var close_button: Button = Button.new()
	close_button.text = CLOSE_TEXT
	close_button.pressed.connect(close)
	_layout.add_child(close_button)
	_close_button = close_button
	_confirm_dialog = _build_confirm_dialog()
	hide()


## Shows the panel with the current values.
func open() -> void:
	AudioManager.play("panel_open")
	_music_slider.set_value_no_signal(GameSettings.get_music_volume())
	_update_volume_label(_music_label, MUSIC_VOLUME_TEXT, _music_slider.value)
	_sfx_slider.set_value_no_signal(GameSettings.get_sfx_volume())
	_update_volume_label(_sfx_label, SFX_VOLUME_TEXT, _sfx_slider.value)
	_sensitivity_slider.set_value_no_signal(GameSettings.get_rotate_sensitivity())
	_update_sensitivity_label(_sensitivity_slider.value)
	_invert_check.set_pressed_no_signal(GameSettings.get_invert_rotation())
	_pause_aging_check.set_pressed_no_signal(GameSettings.is_aging_paused())
	_refresh_size_row()
	_status_label.hide()
	show()
	_fit_to_screen()


## Hides the panel and emits [signal closed].
func close() -> void:
	if visible:
		hide()
		closed.emit()


## Makes the scroll area as tall as the content, or the screen if shorter.
func _fit_to_screen() -> void:
	if not visible:
		return
	var screen: Vector2 = get_viewport_rect().size
	_rows.custom_minimum_size.x = minf(COLUMN_WIDTH, screen.x - (SIDE_MARGIN + ThemeBuilder.PANEL_PADDING) * 2.0)
	# Wrapped texts only know their height once they have been given a width.
	await get_tree().process_frame
	var wanted: float = _rows.get_combined_minimum_size().y
	var available: float = screen.y - SCREEN_MARGIN * 2.0 - ThemeBuilder.PANEL_PADDING * 2.0 \
		- _close_button.get_combined_minimum_size().y - _layout.get_theme_constant("separation")
	_scroll.custom_minimum_size.y = minf(wanted, available)
	# Keep the scroll bar beside the buttons instead of on top of them.
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE if wanted > available else ScrollContainer.SCROLL_MODE_AUTO


func _build_sound_section(rows: VBoxContainer) -> void:
	_add_label(rows, SOUND_HEADING, &"Caption")
	_music_label = _add_label(rows, "", &"")
	_music_slider = _add_volume_slider(rows, _music_label)
	_music_slider.value_changed.connect(func(value: float) -> void:
		AudioManager.set_music_volume(value)
		_update_volume_label(_music_label, MUSIC_VOLUME_TEXT, value))
	_sfx_label = _add_label(rows, "", &"")
	_sfx_slider = _add_volume_slider(rows, _sfx_label)
	_sfx_slider.value_changed.connect(func(value: float) -> void:
		AudioManager.set_sfx_volume(value)
		_update_volume_label(_sfx_label, SFX_VOLUME_TEXT, value))
	# A sample tap when the player lets go, so they hear the new level.
	_sfx_slider.drag_ended.connect(func(_changed: bool) -> void: AudioManager.play("ui_tap"))
	for feature: String in NO_SOUND_HINT_FEATURES:
		if OS.has_feature(feature):
			_add_label(rows, NO_SOUND_HINT, &"Caption")
			break


## A 0..1 slider sharing one row with [param label] (moved into the row),
## keeping the panel short enough for landscape phones.
func _add_volume_slider(rows: VBoxContainer, label: Label) -> HSlider:
	var row: HBoxContainer = HBoxContainer.new()
	rows.add_child(row)
	label.reparent(row)
	label.custom_minimum_size.x = VOLUME_LABEL_WIDTH
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	var slider: HSlider = HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = VOLUME_STEP
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size.y = SLIDER_HEIGHT
	row.add_child(slider)
	return slider


func _update_volume_label(label: Label, text: String, value: float) -> void:
	label.text = text % roundi(value * 100.0)


## Smaller / Larger buttons either side of the current size. A stepper, not
## a slider: the whole screen changes scale at each step, which would pull a
## slider out from under the finger.
func _build_display_section(rows: VBoxContainer) -> void:
	_add_label(rows, DISPLAY_HEADING, &"Caption")
	var row: HBoxContainer = HBoxContainer.new()
	rows.add_child(row)
	_smaller_button = Button.new()
	_smaller_button.text = SMALLER_TEXT
	_smaller_button.pressed.connect(_step_interface_size.bind(-1))
	row.add_child(_smaller_button)
	_size_label = _add_label(row, "", &"")
	_size_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_size_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_larger_button = Button.new()
	_larger_button.text = LARGER_TEXT
	_larger_button.pressed.connect(_step_interface_size.bind(1))
	row.add_child(_larger_button)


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
	_add_label(rows, CAMERA_HEADING, &"Caption")
	_sensitivity_label = _add_label(rows, "", &"")
	_sensitivity_slider = HSlider.new()
	_sensitivity_slider.min_value = GameSettings.MIN_ROTATE_SENSITIVITY
	_sensitivity_slider.max_value = GameSettings.MAX_ROTATE_SENSITIVITY
	_sensitivity_slider.step = SENSITIVITY_STEP
	_sensitivity_slider.custom_minimum_size.y = SLIDER_HEIGHT
	_sensitivity_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sensitivity_slider.value_changed.connect(_on_sensitivity_changed)
	rows.add_child(_sensitivity_slider)
	_invert_check = CheckButton.new()
	_invert_check.text = INVERT_TEXT
	_invert_check.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_invert_check.toggled.connect(GameSettings.set_invert_rotation)
	rows.add_child(_invert_check)


func _build_family_section(rows: VBoxContainer) -> void:
	_add_label(rows, FAMILY_HEADING, &"Caption")
	_pause_aging_check = CheckButton.new()
	_pause_aging_check.text = PAUSE_AGING_TEXT
	_pause_aging_check.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_pause_aging_check.toggled.connect(GameSettings.set_aging_paused)
	rows.add_child(_pause_aging_check)


func _build_save_section(rows: VBoxContainer) -> void:
	_add_label(rows, SAVE_HEADING, &"Caption")
	var reset_button: Button = Button.new()
	reset_button.text = RESET_TEXT
	reset_button.pressed.connect(func() -> void: _confirm_dialog.popup_centered())
	rows.add_child(reset_button)
	_status_label = _add_label(rows, RESET_DONE_TEXT, &"Caption")
	_status_label.hide()


func _build_confirm_dialog() -> ConfirmationDialog:
	var dialog: ConfirmationDialog = ConfirmationDialog.new()
	dialog.title = DIALOG_TITLE
	dialog.dialog_text = DIALOG_TEXT
	dialog.ok_button_text = DIALOG_OK
	dialog.cancel_button_text = DIALOG_CANCEL
	dialog.confirmed.connect(_reset_save)
	add_child(dialog)
	return dialog


func _reset_save() -> void:
	SaveManager.start_new_game()
	_status_label.show()
	save_reset.emit()


func _on_sensitivity_changed(value: float) -> void:
	GameSettings.set_rotate_sensitivity(value)
	_update_sensitivity_label(value)


func _update_sensitivity_label(value: float) -> void:
	_sensitivity_label.text = SENSITIVITY_TEXT % roundi(value * 100.0)


func _add_label(parent: Control, text: String, variation: StringName) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if variation != &"":
		label.theme_type_variation = variation
	parent.add_child(label)
	return label
