## The settings screen: sound volumes, camera preferences, the household's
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

## Width of the panel's content column.
const COLUMN_WIDTH: float = 330.0

## Slider step for the rotate sensitivity.
const SENSITIVITY_STEP: float = 0.05
## Slider step for the volume sliders (0..1).
const VOLUME_STEP: float = 0.05
## Width of the slider names and values, so all sliders line up.
const NAME_WIDTH: float = 86.0
const VALUE_WIDTH: float = 40.0
## Space kept free above and below the panel (plus its own padding) before
## the content starts scrolling on short (landscape phone) screens.
const SCREEN_MARGIN: float = 80.0

## Player-facing text.
const TITLE_TEXT: String = "Settings"
const SOUND_HEADING: String = "Sound"
const MUSIC_VOLUME_TEXT: String = "Music"
const SFX_VOLUME_TEXT: String = "Effects"
## Shown on phones, tablets and the web, where a muted device is the most
## common reason for "no sound".
const NO_SOUND_HINT: String = "No sound? Check your device isn't on silent and its volume is up."
const NO_SOUND_HINT_FEATURES: PackedStringArray = ["web", "mobile"]
const CAMERA_HEADING: String = "Camera"
const SENSITIVITY_TEXT: String = "Rotation"
const INVERT_TEXT: String = "Invert rotation"
const FAMILY_HEADING: String = "Residents"
const PAUSE_AGING_TEXT: String = "Pause aging"
const SAVE_HEADING: String = "Saved game"
const RESET_TEXT: String = "Reset save"
const RESET_DONE_TEXT: String = "Your town has been reset."
const CLOSE_TEXT: String = "Done"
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
var _confirm_dialog: ConfirmationDialog
## Holds the rows so the panel scrolls when the screen is too short for it.
var _scroll: ScrollContainer
var _rows: VBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim: ColorRect = ColorRect.new()
	dim.color = UiStyle.colour("dim")
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var centre: CenterContainer = CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	var panel: PanelContainer = PanelContainer.new()
	panel.theme_type_variation = &"DialogPanel"
	centre.add_child(panel)
	var frame: VBoxContainer = VBoxContainer.new()
	panel.add_child(frame)
	frame.add_child(UiKit.title_plate(TITLE_TEXT))
	var rows: VBoxContainer = VBoxContainer.new()
	rows.custom_minimum_size.x = COLUMN_WIDTH
	rows.add_theme_constant_override(&"separation", 2)
	_rows = rows
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	frame.add_child(_scroll)
	var inner: MarginContainer = MarginContainer.new()
	inner.add_theme_constant_override(&"margin_right", 4)
	inner.add_theme_constant_override(&"margin_bottom", 4)
	inner.add_child(rows)
	_scroll.add_child(inner)
	get_viewport().size_changed.connect(_fit_to_screen)
	_build_sound_section(rows)
	_build_camera_section(rows)
	_build_family_section(rows)
	_build_save_section(rows)
	var close_button: Button = Button.new()
	close_button.text = CLOSE_TEXT
	close_button.theme_type_variation = &"AccentButton"
	close_button.pressed.connect(close)
	frame.add_theme_constant_override(&"separation", 12)
	frame.add_child(close_button)
	_confirm_dialog = _build_confirm_dialog()
	hide()


## Shows the panel with the current values.
func open() -> void:
	AudioManager.play("panel_open")
	_music_slider.set_value_no_signal(GameSettings.get_music_volume())
	_show_percent(_music_label, _music_slider.value)
	_sfx_slider.set_value_no_signal(GameSettings.get_sfx_volume())
	_show_percent(_sfx_label, _sfx_slider.value)
	_sensitivity_slider.set_value_no_signal(GameSettings.get_rotate_sensitivity())
	_update_sensitivity_label(_sensitivity_slider.value)
	_invert_check.set_pressed_no_signal(GameSettings.get_invert_rotation())
	_pause_aging_check.set_pressed_no_signal(GameSettings.is_aging_paused())
	_status_label.hide()
	show()
	_fit_to_screen.call_deferred()


## Hides the panel and emits [signal closed].
func close() -> void:
	if visible:
		hide()
		closed.emit()


## Makes the scroll area as tall as the content, or the screen if shorter.
func _fit_to_screen() -> void:
	var available: float = get_viewport_rect().size.y - SCREEN_MARGIN * 2.0
	_scroll.custom_minimum_size.y = minf(_rows.get_combined_minimum_size().y + 4.0, available)


func _build_sound_section(rows: VBoxContainer) -> void:
	rows.add_child(UiKit.section(SOUND_HEADING, "speaker"))
	_music_slider = _add_slider(rows, MUSIC_VOLUME_TEXT, 0.0, 1.0, VOLUME_STEP)
	_music_label = _music_slider.get_meta(&"value_label")
	_music_slider.value_changed.connect(func(value: float) -> void:
		AudioManager.set_music_volume(value)
		_show_percent(_music_label, value))
	_sfx_slider = _add_slider(rows, SFX_VOLUME_TEXT, 0.0, 1.0, VOLUME_STEP)
	_sfx_label = _sfx_slider.get_meta(&"value_label")
	_sfx_slider.value_changed.connect(func(value: float) -> void:
		AudioManager.set_sfx_volume(value)
		_show_percent(_sfx_label, value))
	# A sample tap when the player lets go, so they hear the new level.
	_sfx_slider.drag_ended.connect(func(_changed: bool) -> void: AudioManager.play("ui_tap"))
	for feature: String in NO_SOUND_HINT_FEATURES:
		if OS.has_feature(feature):
			_add_label(rows, NO_SOUND_HINT, &"Caption")
			break


## One line: name, slider, value.
func _add_slider(rows: VBoxContainer, text: String, low: float, high: float, step: float) -> HSlider:
	var row: HBoxContainer = HBoxContainer.new()
	row.custom_minimum_size.y = 38.0
	rows.add_child(row)
	var name_label: Label = UiKit.label(text)
	name_label.custom_minimum_size.x = NAME_WIDTH
	row.add_child(name_label)
	var slider: HSlider = HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(slider)
	var value_label: Label = UiKit.label("", &"Strong")
	value_label.custom_minimum_size.x = VALUE_WIDTH
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value_label)
	slider.set_meta(&"value_label", value_label)
	return slider


func _add_gap(rows: VBoxContainer) -> void:
	var gap: Control = Control.new()
	gap.custom_minimum_size.y = 6.0
	rows.add_child(gap)


func _show_percent(label: Label, value: float) -> void:
	label.text = "%d%%" % roundi(value * 100.0)


func _build_camera_section(rows: VBoxContainer) -> void:
	_add_gap(rows)
	rows.add_child(UiKit.section(CAMERA_HEADING, "camera"))
	_sensitivity_slider = _add_slider(rows, SENSITIVITY_TEXT, GameSettings.MIN_ROTATE_SENSITIVITY, GameSettings.MAX_ROTATE_SENSITIVITY, SENSITIVITY_STEP)
	_sensitivity_label = _sensitivity_slider.get_meta(&"value_label")
	_sensitivity_slider.value_changed.connect(_on_sensitivity_changed)
	_invert_check = CheckButton.new()
	_invert_check.text = INVERT_TEXT
	_invert_check.toggled.connect(GameSettings.set_invert_rotation)
	rows.add_child(_invert_check)


func _build_family_section(rows: VBoxContainer) -> void:
	_add_gap(rows)
	rows.add_child(UiKit.section(FAMILY_HEADING, "people"))
	_pause_aging_check = CheckButton.new()
	_pause_aging_check.text = PAUSE_AGING_TEXT
	_pause_aging_check.toggled.connect(GameSettings.set_aging_paused)
	rows.add_child(_pause_aging_check)


func _build_save_section(rows: VBoxContainer) -> void:
	_add_gap(rows)
	rows.add_child(UiKit.section(SAVE_HEADING, "save"))
	_add_gap(rows)
	var reset_button: Button = Button.new()
	reset_button.text = RESET_TEXT
	reset_button.theme_type_variation = &"DangerButton"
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
	_show_percent(_sensitivity_label, value)


func _add_label(parent: Control, text: String, variation: StringName) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if variation != &"":
		label.theme_type_variation = variation
	parent.add_child(label)
	return label
