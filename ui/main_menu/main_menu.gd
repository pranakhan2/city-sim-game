## The title screen: Continue / New Game / Settings (/ Quit on desktop).
##
## The project's main scene. SaveManager has already loaded any existing
## save by the time this runs, so Continue just opens the city.
## Starting a new game over an existing save asks for confirmation first.
extends Control

## Working title shown on the menu (the game is not named yet).
const GAME_TITLE: String = "City Sim Game"

## Tag line under the title.
const TAG_LINE: String = "Build a cosy town. Make a family happy."

## Sky gradient behind the menu, top to bottom.
const SKY_TOP_COLOUR: Color = Color(0.55, 0.78, 0.95)
const SKY_BOTTOM_COLOUR: Color = Color(0.98, 0.9, 0.78)

## Width of the menu buttons (they stretch to the column width).
const BUTTON_COLUMN_WIDTH: float = 380.0

## Gap between the title block and the buttons.
const TITLE_GAP: int = 36

var _continue_button: Button
var _new_game_button: Button
var _settings_panel: Control
var _new_game_dialog: ConfirmationDialog


func _ready() -> void:
	_build_background()
	_build_menu_column()
	_settings_panel = _build_settings_panel()
	_new_game_dialog = _build_new_game_dialog()
	_continue_button.visible = SaveManager.has_save()
	# Focus the most likely choice so keyboard/gamepad players can just press Enter.
	(_continue_button if _continue_button.visible else _new_game_button).grab_focus()


func _build_background() -> void:
	var gradient: Gradient = Gradient.new()
	gradient.set_color(0, SKY_TOP_COLOUR)
	gradient.set_color(1, SKY_BOTTOM_COLOUR)
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2(0, 0)
	texture.fill_to = Vector2(0, 1)
	var background: TextureRect = TextureRect.new()
	background.texture = texture
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_SCALE
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)


func _build_menu_column() -> void:
	var centre: CenterContainer = CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(centre)

	var column: VBoxContainer = VBoxContainer.new()
	column.custom_minimum_size.x = BUTTON_COLUMN_WIDTH
	centre.add_child(column)

	var title: Label = Label.new()
	title.text = GAME_TITLE
	title.theme_type_variation = &"HeaderLarge"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)

	var tag_line: Label = Label.new()
	tag_line.text = TAG_LINE
	tag_line.theme_type_variation = &"Caption"
	tag_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(tag_line)

	var gap: Control = Control.new()
	gap.custom_minimum_size.y = TITLE_GAP
	column.add_child(gap)

	_continue_button = _add_menu_button(column, "Continue", _on_continue_pressed, true)
	_new_game_button = _add_menu_button(column, "New Game", _on_new_game_pressed)
	_add_menu_button(column, "Settings", _on_settings_pressed)
	if _platform_has_quit():
		_add_menu_button(column, "Quit", SceneRouter.quit_game)


func _add_menu_button(parent: Control, text: String, on_pressed: Callable, accent: bool = false) -> Button:
	var button: Button = Button.new()
	button.text = text
	if accent:
		button.theme_type_variation = &"AccentButton"
	button.pressed.connect(on_pressed)
	parent.add_child(button)
	return button


## Placeholder settings window; real options arrive in a later milestone.
func _build_settings_panel() -> Control:
	var overlay: CenterContainer = CenterContainer.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.hide()
	add_child(overlay)

	var panel: PanelContainer = PanelContainer.new()
	overlay.add_child(panel)
	var rows: VBoxContainer = VBoxContainer.new()
	panel.add_child(rows)

	var heading: Label = Label.new()
	heading.text = "Settings"
	heading.theme_type_variation = &"HeaderMedium"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(heading)

	var note: Label = Label.new()
	note.text = "Sound, graphics and accessibility\noptions are coming soon."
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(note)

	_add_menu_button(rows, "Close", overlay.hide)
	return overlay


func _build_new_game_dialog() -> ConfirmationDialog:
	var dialog: ConfirmationDialog = ConfirmationDialog.new()
	dialog.title = "Start a new game?"
	dialog.dialog_text = "Your current city will be replaced."
	dialog.ok_button_text = "Start over"
	dialog.cancel_button_text = "Keep my city"
	dialog.confirmed.connect(_start_new_game)
	add_child(dialog)
	return dialog


func _on_continue_pressed() -> void:
	SceneRouter.go_to_city()


func _on_new_game_pressed() -> void:
	if SaveManager.has_save():
		_new_game_dialog.popup_centered()
	else:
		_start_new_game()


func _start_new_game() -> void:
	SaveManager.start_new_game()
	SceneRouter.go_to_city()


func _on_settings_pressed() -> void:
	_settings_panel.show()


## Phones and browsers have no "quit" convention; only desktops get the button.
func _platform_has_quit() -> bool:
	return not (OS.has_feature("mobile") or OS.has_feature("web"))
