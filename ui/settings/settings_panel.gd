## The settings screen: camera preferences and resetting the save.
##
## A full-screen overlay (dimmed background, centred panel) the main menu
## shows. Camera options are stored through [GameSettings] and apply the
## next time a city or home scene opens. "Reset save" asks for
## confirmation, then starts a brand-new game (SaveManager), leaving the
## device preferences alone. Audio sliders will join once the game has sound.
class_name SettingsPanel
extends Control

## The save was reset to a new game (the menu may want to refresh).
signal save_reset
## The panel was closed.
signal closed

## Dim colour behind the panel.
const DIM_COLOUR: Color = Color(0, 0, 0, 0.35)

## Width of the panel's content column.
const COLUMN_WIDTH: float = 520.0

## Slider step for the rotate sensitivity.
const SENSITIVITY_STEP: float = 0.05

## Player-facing text.
const TITLE_TEXT: String = "Settings"
const CAMERA_HEADING: String = "Camera"
const SENSITIVITY_TEXT: String = "Rotate speed: %d%%"
const INVERT_TEXT: String = "Invert camera rotation"
const FULL_GAME_TEXT: String = "Full game unlocked (playtest switch)"
const SAVE_HEADING: String = "Saved game"
const RESET_TEXT: String = "Reset save..."
const RESET_DONE_TEXT: String = "Your town has been reset."
const CLOSE_TEXT: String = "Close"
const DIALOG_TITLE: String = "Reset your saved game?"
const DIALOG_TEXT: String = "Your town, family, home and resources will be\nreplaced by a brand-new game. This can't be undone."
const DIALOG_OK: String = "Reset"
const DIALOG_CANCEL: String = "Keep my town"

var _sensitivity_slider: HSlider
var _sensitivity_label: Label
var _invert_check: CheckButton
## Temporary playtest switch for the one-time full-game unlock (see _build_playtest_section).
var _full_game_check: CheckButton
var _status_label: Label
var _confirm_dialog: ConfirmationDialog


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
	rows.custom_minimum_size.x = COLUMN_WIDTH
	panel.add_child(rows)
	_add_label(rows, TITLE_TEXT, &"HeaderMedium").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_build_camera_section(rows)
	_build_playtest_section(rows)
	_build_save_section(rows)
	var close_button: Button = Button.new()
	close_button.text = CLOSE_TEXT
	close_button.pressed.connect(close)
	rows.add_child(close_button)
	_confirm_dialog = _build_confirm_dialog()
	hide()


## Shows the panel with the current values.
func open() -> void:
	_sensitivity_slider.set_value_no_signal(GameSettings.get_rotate_sensitivity())
	_update_sensitivity_label(_sensitivity_slider.value)
	_invert_check.set_pressed_no_signal(GameSettings.get_invert_rotation())
	_full_game_check.set_pressed_no_signal(GameState.full_game_unlocked)
	_status_label.hide()
	show()


## Hides the panel and emits [signal closed].
func close() -> void:
	if visible:
		hide()
		closed.emit()


func _build_camera_section(rows: VBoxContainer) -> void:
	_add_label(rows, CAMERA_HEADING, &"Caption")
	_sensitivity_label = _add_label(rows, "", &"")
	_sensitivity_slider = HSlider.new()
	_sensitivity_slider.min_value = GameSettings.MIN_ROTATE_SENSITIVITY
	_sensitivity_slider.max_value = GameSettings.MAX_ROTATE_SENSITIVITY
	_sensitivity_slider.step = SENSITIVITY_STEP
	_sensitivity_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sensitivity_slider.value_changed.connect(_on_sensitivity_changed)
	rows.add_child(_sensitivity_slider)
	_invert_check = CheckButton.new()
	_invert_check.text = INVERT_TEXT
	_invert_check.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_invert_check.toggled.connect(GameSettings.set_invert_rotation)
	rows.add_child(_invert_check)


## PLAYTEST ONLY: lets testers switch the full-game unlock on and off until the
## real one-time store purchase exists. Remove this section when the purchase
## flow is implemented. The flag is stored in the save, so it resets with it.
func _build_playtest_section(rows: VBoxContainer) -> void:
	_full_game_check = CheckButton.new()
	_full_game_check.text = FULL_GAME_TEXT
	_full_game_check.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_full_game_check.toggled.connect(GameState.set_full_game_unlocked)
	rows.add_child(_full_game_check)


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
