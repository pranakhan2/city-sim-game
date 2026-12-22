## The always-on-top heads-up display for the city view.
##
## Shows a chip per resource (coins / materials / supplies, from
## data/resources.json), the city level with an xp bar, and a Menu button.
## Keeps clear of phone notches / system bars ([SafeArea]).
## It never reads other systems' nodes: it listens to EventBus and reads
## GameState only to draw its initial values.
##
## Usage: instance [code]ui/hud/hud.tscn[/code] in any scene. Other screens
## may add their own buttons via [method add_action_button] and small
## status widgets (e.g. family happiness) via [method add_status_control].
class_name Hud
extends CanvasLayer

## Draw above the 3D world and city UI, below mini-game overlays and fades.
const HUD_LAYER: int = 10

## Gap between the HUD and the screen edges.
const SCREEN_MARGIN: int = 12

## Diameter of the coloured circle on each resource chip.
const CHIP_ICON_SIZE: Vector2 = Vector2(44, 44)

## Font size of the letter inside the chip icon.
const CHIP_ICON_FONT_SIZE: int = 24

## Smallest width of a chip's amount so the HUD does not jitter as numbers grow.
const CHIP_AMOUNT_MIN_WIDTH: float = 90.0

## Used instead when everything would only just not fit on one row, with
## the gap between items.
const TIGHT_AMOUNT_MIN_WIDTH: float = 56.0
const TIGHT_SEPARATION: int = 8

## Size of the xp progress bar.
const XP_BAR_SIZE: Vector2 = Vector2(136, 18)

## How much a value "pops" when it changes, and for how long.
const PULSE_SCALE: float = 1.25
const PULSE_SECONDS: float = 0.25

## Level chip texts. At the free version's level cap the chip says so,
## instead of showing a full xp bar that silently stops moving.
const LEVEL_TEXT: String = "Level %d"
const CAPPED_TEXT: String = "Full game: more levels"
const CAPPED_TOOLTIP: String = "You've reached the highest free level. Your xp keeps counting, so unlocking the full game raises your level straight away."
const CAPPED_FONT_SIZE: int = 15

## Thin padding used inside the compact HUD panels.
const COMPACT_PANEL_PADDING: Vector2 = Vector2(18, 8)

## Resource id -> amount Label.
var _amount_labels: Dictionary = {}
var _level_label: Label
var _xp_bar: ProgressBar
var _capped_label: Label
var _level_panel: PanelContainer
## Screen-specific buttons (Build, Games...) and the always-present level
## chip + Menu. Normally both sit in one right-aligned row
## ([member _right_buttons]); when that row is wider than the screen
## (portrait, with many buttons) the system group moves onto its own row
## of the bar instead of overflowing off the right edge.
var _right_buttons: HBoxContainer
var _action_buttons: HBoxContainer
var _system_buttons: HBoxContainer
var _bar: HFlowContainer
var _resource_panel: PanelContainer
var _resource_row: HBoxContainer
var _root: MarginContainer


func _ready() -> void:
	layer = HUD_LAYER
	_build()
	_apply_safe_area()
	get_viewport().size_changed.connect(_apply_safe_area)
	get_viewport().size_changed.connect(_fit_to_width)
	_refresh_all()
	_fit_to_width()
	EventBus.resources_changed.connect(_on_resources_changed)
	EventBus.city_level_changed.connect(_on_city_level_changed)
	EventBus.city_xp_changed.connect(_on_city_xp_changed)
	EventBus.game_loaded.connect(_refresh_all)
	EventBus.full_game_unlock_changed.connect(_refresh_cap_hint.unbind(1))


## Adds a button to the HUD's action group (left of the level chip and
## Menu) and returns it. Lets other screens (city Build and Games, debug
## tools) share the HUD bar. Buttons appear in the order added.
func add_action_button(text: String, on_pressed: Callable) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.pressed.connect(on_pressed)
	_action_buttons.add_child(button)
	_fit_to_width.call_deferred()
	return button


## Adds a compact status widget (e.g. the family happiness chip) to the end
## of the resource bar, so it stays on the first row even in portrait.
func add_status_control(control: Control) -> void:
	_resource_row.add_child(control)
	_fit_to_width.call_deferred()


## Y coordinate (pixels) of the bottom of the HUD bar, so screens can
## place panels just below it (it wraps onto two rows in portrait).
func get_bottom_edge() -> float:
	return _root.get_global_rect().end.y


## Formats a number with thousands separators, e.g. 12500 -> "12,500".
static func format_amount(amount: int) -> String:
	var digits: String = str(absi(amount))
	var grouped: String = ""
	while digits.length() > 3:
		grouped = "," + digits.substr(digits.length() - 3) + grouped
		digits = digits.substr(0, digits.length() - 3)
	return ("-" if amount < 0 else "") + digits + grouped


# --- Building the layout -----------------------------------------------------

func _build() -> void:
	var root: MarginContainer = MarginContainer.new()
	root.set_anchors_preset(Control.PRESET_TOP_WIDE)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "right", "top", "bottom"]:
		root.add_theme_constant_override("margin_" + side, SCREEN_MARGIN)
	add_child(root)
	_root = root

	# Flow container wraps the right-hand group under the resources on narrow
	# portrait screens instead of overflowing.
	var bar: HFlowContainer = HFlowContainer.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bar)

	_resource_panel = _build_resource_panel()
	bar.add_child(_resource_panel)

	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(spacer)
	_bar = bar

	_right_buttons = HBoxContainer.new()
	_right_buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(_right_buttons)
	_action_buttons = HBoxContainer.new()
	_action_buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_right_buttons.add_child(_action_buttons)
	_system_buttons = HBoxContainer.new()
	_system_buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_right_buttons.add_child(_system_buttons)
	_system_buttons.add_child(_build_level_panel())
	# Speaker button: sound on/off at a glance, beside Menu.
	_system_buttons.add_child(SoundToggleButton.new())
	var menu_button: Button = Button.new()
	menu_button.text = "Menu"
	menu_button.pressed.connect(_on_menu_pressed)
	_system_buttons.add_child(menu_button)


func _build_resource_panel() -> PanelContainer:
	var panel: PanelContainer = _compact_panel()
	_resource_row = HBoxContainer.new()
	panel.add_child(_resource_row)
	for definition: Dictionary in GameData.get_resource_definitions():
		_resource_row.add_child(_build_resource_chip(definition))
	return panel


func _build_resource_chip(definition: Dictionary) -> HBoxContainer:
	var chip: HBoxContainer = HBoxContainer.new()
	chip.tooltip_text = String(definition.get("name", ""))
	chip.add_child(_build_chip_icon(definition))
	var amount: Label = Label.new()
	amount.custom_minimum_size.x = CHIP_AMOUNT_MIN_WIDTH
	amount.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	chip.add_child(amount)
	_amount_labels[String(definition.get("id", ""))] = amount
	return chip


func _build_chip_icon(definition: Dictionary) -> Panel:
	var icon: Panel = Panel.new()
	icon.custom_minimum_size = CHIP_ICON_SIZE
	# Keep the circle round even when the row is taller than the icon.
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var circle: StyleBoxFlat = StyleBoxFlat.new()
	circle.bg_color = PlaceholderArt.colour_from_definition(definition)
	circle.set_corner_radius_all(int(CHIP_ICON_SIZE.x / 2.0))
	icon.add_theme_stylebox_override("panel", circle)
	var letter: Label = Label.new()
	letter.text = String(definition.get("icon_text", "?"))
	letter.set_anchors_preset(Control.PRESET_FULL_RECT)
	letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	letter.add_theme_font_size_override("font_size", CHIP_ICON_FONT_SIZE)
	letter.add_theme_color_override("font_color", Color.WHITE)
	icon.add_child(letter)
	return icon


func _build_level_panel() -> PanelContainer:
	var panel: PanelContainer = _compact_panel()
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	panel.add_child(column)
	_level_label = Label.new()
	_level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_level_label)
	_xp_bar = ProgressBar.new()
	_xp_bar.custom_minimum_size = XP_BAR_SIZE
	_xp_bar.show_percentage = false
	_xp_bar.max_value = 1.0
	_xp_bar.step = 0.0
	column.add_child(_xp_bar)
	_capped_label = Label.new()
	_capped_label.text = CAPPED_TEXT
	_capped_label.theme_type_variation = &"Caption"
	_capped_label.add_theme_font_size_override("font_size", CAPPED_FONT_SIZE)
	_capped_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_capped_label)
	_level_panel = panel
	return panel


## A PanelContainer with tighter padding than the default theme panel, so
## the HUD stays slim.
func _compact_panel() -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	var base_style: StyleBox = panel.get_theme_stylebox("panel")
	if base_style is StyleBoxFlat:
		var style: StyleBoxFlat = base_style.duplicate()
		style.content_margin_left = COMPACT_PANEL_PADDING.x
		style.content_margin_right = COMPACT_PANEL_PADDING.x
		style.content_margin_top = COMPACT_PANEL_PADDING.y
		style.content_margin_bottom = COMPACT_PANEL_PADDING.y
		panel.add_theme_stylebox_override("panel", style)
	return panel


## Keeps the bar clear of notches, rounded corners and system bars.
func _apply_safe_area() -> void:
	var insets: Dictionary = SafeArea.get_insets(get_viewport())
	for side: String in ["left", "right", "top"]:
		_root.add_theme_constant_override("margin_" + side, SCREEN_MARGIN + roundi(float(insets[side])))


## Lays the bar out for the screen: one row if at all possible (closing up
## the gaps first if that is what it takes), else the buttons on a second
## row, else the level chip and Menu on a third.
func _fit_to_width() -> void:
	var available: float = _root.get_viewport_rect().size.x - _root.get_theme_constant("margin_left") - _root.get_theme_constant("margin_right")
	_set_tight(false)
	if _one_row_width() > available:
		_set_tight(true)
	var together: float = _action_buttons.get_combined_minimum_size().x + _system_buttons.get_combined_minimum_size().x \
		+ _right_buttons.get_theme_constant("separation")
	var split: bool = together > available
	if split and _system_buttons.get_parent() == _right_buttons:
		_right_buttons.remove_child(_system_buttons)
		_bar.add_child(_system_buttons)
	elif not split and _system_buttons.get_parent() == _bar:
		_bar.remove_child(_system_buttons)
		_right_buttons.add_child(_system_buttons)


## Width of the whole bar on a single row, at the current tightness.
func _one_row_width() -> float:
	return _resource_panel.get_combined_minimum_size().x + _action_buttons.get_combined_minimum_size().x \
		+ _system_buttons.get_combined_minimum_size().x + _right_buttons.get_theme_constant("separation") \
		+ _bar.get_theme_constant("h_separation") * 2.0


## Closes up (or restores) the gaps between the bar's items.
func _set_tight(tight: bool) -> void:
	for row: HBoxContainer in [_resource_row, _right_buttons, _action_buttons, _system_buttons]:
		if tight:
			row.add_theme_constant_override("separation", TIGHT_SEPARATION)
		else:
			row.remove_theme_constant_override("separation")
	for label: Label in _amount_labels.values():
		label.custom_minimum_size.x = TIGHT_AMOUNT_MIN_WIDTH if tight else CHIP_AMOUNT_MIN_WIDTH


# --- Updating ----------------------------------------------------------------

func _refresh_all() -> void:
	for resource_id: Variant in _amount_labels:
		(_amount_labels[resource_id] as Label).text = format_amount(GameState.get_resource(String(resource_id)))
	_level_label.text = LEVEL_TEXT % GameState.city_level
	_xp_bar.value = GameState.get_level_progress()
	_refresh_cap_hint()


func _on_resources_changed(resources: Dictionary) -> void:
	for resource_id: Variant in _amount_labels:
		var label: Label = _amount_labels[resource_id]
		var new_text: String = format_amount(int(resources.get(resource_id, 0)))
		if label.text != new_text:
			label.text = new_text
			_fit_to_width.call_deferred()
			_pulse(label)


func _on_city_level_changed(level: int) -> void:
	_level_label.text = LEVEL_TEXT % level
	_pulse(_level_label)
	_refresh_cap_hint()


func _on_city_xp_changed(_xp: int, level_progress: float) -> void:
	_xp_bar.value = level_progress


func _refresh_cap_hint() -> void:
	var capped: bool = GameState.is_at_free_level_cap()
	_capped_label.visible = capped
	_level_panel.tooltip_text = CAPPED_TOOLTIP if capped else ""


func _on_menu_pressed() -> void:
	SaveManager.save_game()
	SceneRouter.go_to_main_menu()


## Briefly scales a control up and back to draw the eye to a change.
func _pulse(control: Control) -> void:
	control.pivot_offset = control.size / 2.0
	var tween: Tween = control.create_tween()
	tween.tween_property(control, "scale", Vector2.ONE * PULSE_SCALE, PULSE_SECONDS / 2.0)
	tween.tween_property(control, "scale", Vector2.ONE, PULSE_SECONDS / 2.0)
