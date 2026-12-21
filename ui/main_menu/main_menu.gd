## The title screen (the project's main scene).
##
## Layout, over a living 3D backdrop ([MenuBackdrop]):
## - the game logo ([GameLogo]) and tag line;
## - one big primary action: Continue (with a one-line [SaveSummary]) when a
##   save exists, otherwise New Game;
## - secondary actions: New Game (asks before replacing a save), Settings
##   ([SettingsPanel]), About ([AboutPanel]) and Quit (desktop only);
## - a small version label in the bottom-right corner.
## Landscape screens put the logo and buttons in a column on the left and
## the town on the right; portrait screens put the logo at the top, the
## buttons at the bottom and the town between. Everything keeps clear of
## phone notches ([SafeArea]).
##
## The first time the menu opens after the game starts it plays the
## [SplashScreen] on top, whose logo glides into this menu's logo. Coming
## back from the city it just slides the buttons in.
##
## SaveManager has already loaded any existing save by the time this runs,
## so Continue just opens the city.
extends Control

## Tag line under the logo.
const TAG_LINE: String = "Build a cosy town. Make a family happy."

## Button texts.
const CONTINUE_TEXT: String = "Continue"
const NEW_GAME_TEXT: String = "New Game"
const NEW_GAME_SUBTITLE: String = "Start a brand-new town"
const SETTINGS_TEXT: String = "Settings"
const ABOUT_TEXT: String = "About"
const QUIT_TEXT: String = "Quit"

## New-game confirmation (shown only when a save would be replaced).
const NEW_GAME_DIALOG_TITLE: String = "Start a new game?"
const NEW_GAME_DIALOG_TEXT: String = "Your current town will be replaced."
const NEW_GAME_DIALOG_OK: String = "Start over"
const NEW_GAME_DIALOG_CANCEL: String = "Keep my town"

## Primary button: height, title font size, and its text colour.
const PRIMARY_HEIGHT: float = 100.0
const PRIMARY_TITLE_FONT_SIZE: int = 34
const PRIMARY_SUBTITLE_FONT_SIZE: int = 20
const PRIMARY_TEXT_COLOUR: Color = Color(1, 1, 1)
const PRIMARY_SUBTITLE_ALPHA: float = 0.92
## Tag line text size.
const TAG_LINE_FONT_SIZE: int = 23
## Gaps: between the logo and tag line, and between the header and the buttons.
const TAG_LINE_GAP: float = 4.0
const HEADER_GAP: float = 26.0
## Gap between buttons in the actions column.
const BUTTON_GAP: int = 12

## Landscape layout: column width as a share of the screen (clamped), its
## distance from the left edge, and the smallest logo height allowed when
## the screen is short.
const COLUMN_WIDTH_RATIO: float = 0.36
const COLUMN_MIN_WIDTH: float = 400.0
const COLUMN_MAX_WIDTH: float = 480.0
const COLUMN_LEFT_MARGIN: float = 64.0
const MIN_LOGO_HEIGHT: float = 120.0
## Portrait layout: widest logo and button column, side margin, and the
## space above the logo / below the buttons.
const PORTRAIT_LOGO_MAX_WIDTH: float = 640.0
const PORTRAIT_COLUMN_MAX_WIDTH: float = 520.0
const PORTRAIT_SIDE_MARGIN: float = 48.0
const PORTRAIT_TOP_MARGIN: float = 56.0
const PORTRAIT_BOTTOM_MARGIN: float = 76.0
## Space always kept between the UI and the screen's top/bottom edge.
const EDGE_MARGIN: float = 24.0

## The cream wash behind the UI that keeps it readable over the 3D town:
## colour, strongest opacity, and how far past the UI it fades out.
const SCRIM_COLOUR: Color = Color(1.0, 0.97, 0.9)
const SCRIM_ALPHA: float = 0.82
const SCRIM_FADE_DISTANCE: float = 220.0

## Version label colour and distance from the corner.
const VERSION_COLOUR: Color = Color(0.17, 0.18, 0.23, 0.7)
const VERSION_MARGIN: float = 16.0

## Entrance animation: slide distance, length, stagger between buttons,
## delay after the splash's glide starts, and the header's fade length.
const ENTRANCE_SLIDE: float = 56.0
const ENTRANCE_SECONDS: float = 0.38
const ENTRANCE_STAGGER: float = 0.06
const ENTRANCE_AFTER_SPLASH_DELAY: float = 0.3
const HEADER_FADE_SECONDS: float = 0.35

var _backdrop: MenuBackdrop
var _scrim: Control
## Holds the logo and tag line (placed by hand: see [method _place_header]).
var _header: Control
var _logo: GameLogo
var _tag_line: Label
var _actions: VBoxContainer
var _primary_button: Button
var _version_label: Label
var _settings_panel: SettingsPanel
## Speaker button (sound on/off), in the top-right corner.
var _sound_button: SoundToggleButton
var _about_panel: AboutPanel
var _new_game_dialog: ConfirmationDialog
var _is_portrait: bool = false
## Running entrance tweens (killed if the layout changes mid-animation).
var _entrance_tweens: Array[Tween] = []
## True while the splash is on screen (focus is given once it is done).
var _splash_playing: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop = MenuBackdrop.new()
	add_child(_backdrop)
	_scrim = Control.new()
	_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scrim.draw.connect(_draw_scrim)
	add_child(_scrim)
	_build_header()
	_actions = VBoxContainer.new()
	_actions.add_theme_constant_override(&"separation", BUTTON_GAP)
	add_child(_actions)
	_build_version_label()
	_sound_button = SoundToggleButton.new()
	add_child(_sound_button)
	_settings_panel = _build_settings_panel()
	_about_panel = _build_about_panel()
	_new_game_dialog = _build_new_game_dialog()
	_rebuild_actions()
	get_viewport().size_changed.connect(_layout)
	_layout()
	if SplashScreen.should_play(self):
		_play_splash()
	else:
		_logo.show_revealed()
		_animate_in(0.0, true)


# --- Building ----------------------------------------------------------------------

func _build_header() -> void:
	_header = Control.new()
	_header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_header)
	_logo = GameLogo.new()
	_header.add_child(_logo)
	_tag_line = Label.new()
	_tag_line.text = TAG_LINE
	_tag_line.add_theme_font_size_override(&"font_size", TAG_LINE_FONT_SIZE)
	_tag_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tag_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_header.add_child(_tag_line)


## (Re)creates the buttons for the current save state.
func _rebuild_actions() -> void:
	for child: Node in _actions.get_children():
		_actions.remove_child(child)
		child.queue_free()
	var has_save: bool = SaveManager.has_save()
	if has_save:
		_primary_button = _add_primary_button(CONTINUE_TEXT, SaveSummary.describe(), _on_continue_pressed)
		_add_secondary_button(NEW_GAME_TEXT, _on_new_game_pressed)
	else:
		_primary_button = _add_primary_button(NEW_GAME_TEXT, NEW_GAME_SUBTITLE, _on_new_game_pressed)
	_add_secondary_button(SETTINGS_TEXT, _settings_panel.open)
	_add_secondary_button(ABOUT_TEXT, _about_panel.open)
	if _platform_has_quit():
		_add_secondary_button(QUIT_TEXT, SceneRouter.quit_game)
	_link_focus_loop()


## The big orange button: a title with a smaller line of detail under it.
func _add_primary_button(title: String, subtitle: String, on_pressed: Callable) -> Button:
	var button: Button = Button.new()
	button.theme_type_variation = &"AccentButton"
	button.custom_minimum_size.y = PRIMARY_HEIGHT
	button.tooltip_text = subtitle
	var lines: VBoxContainer = VBoxContainer.new()
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.add_theme_constant_override(&"separation", 0)
	lines.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	button.add_child(lines)
	lines.add_child(_make_button_line(title, PRIMARY_TITLE_FONT_SIZE, 1.0))
	lines.add_child(_make_button_line(subtitle, PRIMARY_SUBTITLE_FONT_SIZE, PRIMARY_SUBTITLE_ALPHA))
	_finish_button(button, on_pressed)
	return button


func _make_button_line(text: String, font_size: int, alpha: float) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override(&"font_size", font_size)
	var colour: Color = PRIMARY_TEXT_COLOUR
	colour.a = alpha
	label.add_theme_color_override(&"font_color", colour)
	return label


func _add_secondary_button(text: String, on_pressed: Callable) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.theme_type_variation = &"SecondaryButton"
	_finish_button(button, on_pressed)
	return button


func _finish_button(button: Button, on_pressed: Callable) -> void:
	button.pressed.connect(on_pressed)
	ButtonJuice.attach(button)
	_actions.add_child(button)


## Up from the first button goes to the last and down from the last to the
## first, so keyboard and gamepad players can cycle through the menu.
func _link_focus_loop() -> void:
	var buttons: Array[Node] = _actions.get_children()
	if buttons.size() < 2:
		return
	var first: Control = buttons[0]
	var last: Control = buttons[buttons.size() - 1]
	first.focus_neighbor_top = first.get_path_to(last)
	last.focus_neighbor_bottom = last.get_path_to(first)


func _build_version_label() -> void:
	_version_label = Label.new()
	_version_label.text = GameInfo.get_version_label()
	_version_label.theme_type_variation = &"Caption"
	_version_label.add_theme_color_override(&"font_color", VERSION_COLOUR)
	_version_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_version_label)
	# Hidden playtest switch: tapping the version 7 times turns debug mode on.
	DebugMode.attach_unlock_gesture(_version_label)


func _build_settings_panel() -> SettingsPanel:
	var panel: SettingsPanel = SettingsPanel.new()
	add_child(panel)
	panel.save_reset.connect(_on_save_reset)
	panel.closed.connect(_focus_primary)
	return panel


func _build_about_panel() -> AboutPanel:
	var panel: AboutPanel = AboutPanel.new()
	add_child(panel)
	panel.closed.connect(_focus_primary)
	return panel


func _build_new_game_dialog() -> ConfirmationDialog:
	var dialog: ConfirmationDialog = ConfirmationDialog.new()
	dialog.title = NEW_GAME_DIALOG_TITLE
	dialog.dialog_text = NEW_GAME_DIALOG_TEXT
	dialog.ok_button_text = NEW_GAME_DIALOG_OK
	dialog.cancel_button_text = NEW_GAME_DIALOG_CANCEL
	dialog.confirmed.connect(_start_new_game)
	dialog.canceled.connect(_focus_primary)
	add_child(dialog)
	return dialog


# --- Layout -----------------------------------------------------------------------

## Places the header, buttons and version label for the current screen
## shape, and tells the backdrop where the town can be seen.
func _layout() -> void:
	_stop_entrance()
	var screen: Vector2 = get_viewport_rect().size
	var insets: Dictionary = SafeArea.get_insets(get_viewport())
	var safe: Rect2 = Rect2(
		Vector2(float(insets["left"]), float(insets["top"])),
		screen - Vector2(float(insets["left"]) + float(insets["right"]), float(insets["top"]) + float(insets["bottom"])))
	_is_portrait = screen.y > screen.x
	var town_area: Rect2 = _layout_portrait(safe) if _is_portrait else _layout_landscape(safe)
	var version_size: Vector2 = _version_label.get_combined_minimum_size()
	_version_label.size = version_size
	_version_label.position = safe.end - version_size - Vector2.ONE * VERSION_MARGIN
	_sound_button.size = _sound_button.custom_minimum_size
	_sound_button.position = Vector2(safe.end.x - _sound_button.size.x - VERSION_MARGIN, safe.position.y + VERSION_MARGIN)
	_backdrop.frame_area(town_area)
	_scrim.queue_redraw()


## Logo and buttons in one column on the left; returns the town's area (right).
func _layout_landscape(safe: Rect2) -> Rect2:
	var width: float = clampf(safe.size.x * COLUMN_WIDTH_RATIO, COLUMN_MIN_WIDTH, COLUMN_MAX_WIDTH)
	_actions.custom_minimum_size.x = width
	var actions_height: float = _actions.get_combined_minimum_size().y
	var tag_height: float = _tag_line_height(width)
	# The logo takes whatever height is left, up to its natural size.
	var free_height: float = safe.size.y - EDGE_MARGIN * 2.0 - actions_height - HEADER_GAP - tag_height - TAG_LINE_GAP
	var logo_height: float = clampf(free_height, MIN_LOGO_HEIGHT, width * GameLogo.DESIGN_SIZE.y / GameLogo.DESIGN_SIZE.x)
	var header_height: float = logo_height + TAG_LINE_GAP + tag_height
	var total: float = header_height + HEADER_GAP + actions_height
	var left: float = safe.position.x + COLUMN_LEFT_MARGIN
	var top: float = safe.position.y + maxf((safe.size.y - total) / 2.0, EDGE_MARGIN)
	_place_header(Vector2(left, top), width, logo_height, tag_height)
	_place(_actions, Vector2(left, top + header_height + HEADER_GAP), Vector2(width, actions_height))
	var town_left: float = left + width
	return Rect2(town_left, safe.position.y, safe.end.x - town_left, safe.size.y)


## Logo at the top, buttons at the bottom; returns the town's area (between).
func _layout_portrait(safe: Rect2) -> Rect2:
	var logo_width: float = minf(safe.size.x - PORTRAIT_SIDE_MARGIN, PORTRAIT_LOGO_MAX_WIDTH)
	var logo_height: float = logo_width * GameLogo.DESIGN_SIZE.y / GameLogo.DESIGN_SIZE.x
	var tag_height: float = _tag_line_height(logo_width)
	var header_height: float = logo_height + TAG_LINE_GAP + tag_height
	var column_width: float = minf(safe.size.x - PORTRAIT_SIDE_MARGIN * 2.0, PORTRAIT_COLUMN_MAX_WIDTH)
	_actions.custom_minimum_size.x = column_width
	var actions_height: float = _actions.get_combined_minimum_size().y
	var header_top: float = safe.position.y + PORTRAIT_TOP_MARGIN
	var actions_top: float = safe.end.y - PORTRAIT_BOTTOM_MARGIN - actions_height
	_place_header(Vector2(safe.get_center().x - logo_width / 2.0, header_top), logo_width, logo_height, tag_height)
	_place(_actions, Vector2(safe.get_center().x - column_width / 2.0, actions_top), Vector2(column_width, actions_height))
	var town_top: float = header_top + header_height
	return Rect2(safe.position.x, town_top, safe.size.x, maxf(actions_top - town_top, 1.0))


## Puts the header at [param top_left]: the logo, with the tag line under it.
## Placed by hand rather than with a container, because a wrapping label
## only knows its height once its width is known.
func _place_header(top_left: Vector2, width: float, logo_height: float, tag_height: float) -> void:
	_place(_header, top_left, Vector2(width, logo_height + TAG_LINE_GAP + tag_height))
	_place(_logo, Vector2.ZERO, Vector2(width, logo_height))
	_place(_tag_line, Vector2(0.0, logo_height + TAG_LINE_GAP), Vector2(width, tag_height))


## Height the tag line needs at [param width] (it may wrap on narrow columns).
func _tag_line_height(width: float) -> float:
	var font: Font = _tag_line.get_theme_font(&"font")
	return font.get_multiline_string_size(TAG_LINE, HORIZONTAL_ALIGNMENT_CENTER, width, TAG_LINE_FONT_SIZE).y


func _place(control: Control, top_left: Vector2, control_size: Vector2) -> void:
	control.position = top_left
	control.size = control_size


## The cream wash behind the UI: a band on the left in landscape, or bands
## at the top and bottom in portrait, fading out towards the town.
func _draw_scrim() -> void:
	var screen: Vector2 = _scrim.size
	var solid: Color = SCRIM_COLOUR
	solid.a = SCRIM_ALPHA
	var clear: Color = SCRIM_COLOUR
	clear.a = 0.0
	if _is_portrait:
		var header_bottom: float = _header.position.y + _header.size.y
		_gradient_band(Rect2(0, 0, screen.x, header_bottom), Vector2.DOWN, solid, solid)
		_gradient_band(Rect2(0, header_bottom, screen.x, SCRIM_FADE_DISTANCE), Vector2.DOWN, solid, clear)
		var actions_top: float = _actions.position.y
		_gradient_band(Rect2(0, actions_top - SCRIM_FADE_DISTANCE, screen.x, SCRIM_FADE_DISTANCE), Vector2.DOWN, clear, solid)
		_gradient_band(Rect2(0, actions_top, screen.x, screen.y - actions_top), Vector2.DOWN, solid, solid)
	else:
		var column_right: float = _actions.position.x + _actions.size.x
		_gradient_band(Rect2(0, 0, column_right, screen.y), Vector2.RIGHT, solid, solid)
		_gradient_band(Rect2(column_right, 0, SCRIM_FADE_DISTANCE * 1.5, screen.y), Vector2.RIGHT, solid, clear)


## A rectangle whose colour runs from [param from_colour] to [param to_colour]
## along [param direction] (RIGHT or DOWN).
func _gradient_band(rect: Rect2, direction: Vector2, from_colour: Color, to_colour: Color) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var points: PackedVector2Array = PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])
	var colours: PackedColorArray
	if direction == Vector2.RIGHT:
		colours = PackedColorArray([from_colour, to_colour, to_colour, from_colour])
	else:
		colours = PackedColorArray([from_colour, from_colour, to_colour, to_colour])
	_scrim.draw_polygon(points, colours)


# --- Splash and entrance ------------------------------------------------------------

func _play_splash() -> void:
	_splash_playing = true
	_logo.modulate.a = 0.0
	_tag_line.modulate.a = 0.0
	for button: Node in _actions.get_children():
		(button as Control).modulate.a = 0.0
	_version_label.modulate.a = 0.0
	var splash: SplashScreen = SplashScreen.new()
	add_child(splash)
	splash.outro_started.connect(func() -> void: _animate_in(ENTRANCE_AFTER_SPLASH_DELAY, false))
	splash.finished.connect(_on_splash_finished)
	splash.play(_logo)


func _on_splash_finished() -> void:
	_splash_playing = false
	_logo.show_revealed()
	_logo.modulate.a = 1.0
	_focus_primary()


## Slides the buttons in one after another (and fades the header in when
## [param include_logo] is true; after the splash, the splash's own logo
## lands on it instead).
func _animate_in(delay: float, include_logo: bool) -> void:
	# Wait one frame so the containers have placed the buttons.
	await get_tree().process_frame
	_stop_entrance()
	var header_tween: Tween = create_tween().set_parallel(true)
	if include_logo:
		_logo.modulate.a = 0.0
		header_tween.tween_property(_logo, "modulate:a", 1.0, HEADER_FADE_SECONDS)
	_tag_line.modulate.a = 0.0
	header_tween.tween_property(_tag_line, "modulate:a", 1.0, HEADER_FADE_SECONDS).set_delay(delay)
	_version_label.modulate.a = 0.0
	header_tween.tween_property(_version_label, "modulate:a", 1.0, HEADER_FADE_SECONDS).set_delay(delay)
	_entrance_tweens.append(header_tween)
	var buttons: Array[Node] = _actions.get_children()
	for index: int in buttons.size():
		var button: Control = buttons[index]
		var resting_x: float = button.position.x
		button.position.x = resting_x - ENTRANCE_SLIDE
		button.modulate.a = 0.0
		var tween: Tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var start: float = delay + index * ENTRANCE_STAGGER
		tween.tween_property(button, "position:x", resting_x, ENTRANCE_SECONDS).set_delay(start)
		tween.tween_property(button, "modulate:a", 1.0, ENTRANCE_SECONDS * 0.6).set_delay(start)
		_entrance_tweens.append(tween)
	if not _splash_playing:
		_focus_primary()


## Ends any entrance animation at once (used when the layout changes).
func _stop_entrance() -> void:
	for tween: Tween in _entrance_tweens:
		if tween.is_valid():
			tween.kill()
	_entrance_tweens.clear()
	if _actions == null:
		return
	for button: Node in _actions.get_children():
		(button as Control).modulate.a = 1.0
	_tag_line.modulate.a = 1.0
	_version_label.modulate.a = 1.0
	if not _splash_playing:
		_logo.modulate.a = 1.0
	_actions.queue_sort()


# --- Actions ------------------------------------------------------------------------

## Focuses the primary button so keyboard / gamepad players can just press Enter.
func _focus_primary() -> void:
	if is_instance_valid(_primary_button) and not _splash_playing:
		_primary_button.grab_focus()


func _on_continue_pressed() -> void:
	SceneRouter.go_to_city()


func _on_new_game_pressed() -> void:
	if SaveManager.has_save():
		_new_game_dialog.popup_centered()
	else:
		_start_new_game()


func _start_new_game() -> void:
	# A second tap while the fade runs must not reset the fresh game again.
	if SceneRouter.is_transitioning():
		return
	SaveManager.start_new_game()
	SceneRouter.go_to_city()


## The save was reset from Settings: refresh the buttons and the backdrop.
func _on_save_reset() -> void:
	_rebuild_actions()
	_backdrop.rebuild()
	_layout.call_deferred()


## Phones and browsers have no "quit" convention; only desktops get the button.
func _platform_has_quit() -> bool:
	return not (OS.has_feature("mobile") or OS.has_feature("web"))
