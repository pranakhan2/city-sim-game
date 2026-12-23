## The always-on-top heads-up display for the city view and the home.
##
## Top left: a slim status row - city level ([LevelBadge]), a chip per
## resource (data/resources.json), whatever screens add. Top right: sound
## and menu (bottom left on an upright phone, where the row is full).
## Bottom right, within thumb reach: the dock with the screen's main
## actions (Build, Games). Keeps clear of notches and system bars
## ([SafeArea]). It never reads other systems' nodes: it listens to EventBus
## and reads GameState only to draw its initial values.
##
## Usage: instance [code]ui/hud/hud.tscn[/code] in any scene. Other screens
## may add their own buttons via [method add_action_button] and small
## status widgets (e.g. family happiness) via [method add_status_control].
class_name Hud
extends CanvasLayer

## Draw above the 3D world and city UI, below mini-game overlays and fades.
const HUD_LAYER: int = 10

## Layout in points: gap between chips, the same when space is tight,
## between dock buttons, chip height and icon, dock button size.
const CHIP_GAP: float = 6.0
const TIGHT_CHIP_GAP: float = 4.0
const DOCK_GAP: float = 10.0
const CHIP_HEIGHT: float = 36.0
const CHIP_ICON: float = 22.0
const CHIP_INNER_GAP: float = 4.0
const DOCK_BUTTON: Vector2 = Vector2(72.0, 62.0)

## How much a value "pops" when it changes, and for how long.
const PULSE_SCALE: float = 1.25
const PULSE_SECONDS: float = 0.25

## Level badge tooltip, and the note shown beside it at the free version's
## level cap (instead of a full xp ring that silently stops moving).
const LEVEL_TEXT: String = "Level %d"
const CAPPED_TEXT: String = "Full game: more levels"
const CAPPED_TOOLTIP: String = "You've reached the highest free level. Your xp keeps counting, so unlocking the full game raises your level straight away."

## Resource id -> amount Label.
var _amount_labels: Dictionary = {}
var _level: LevelBadge
var _capped_chip: PanelContainer
## The three groups, each in its own edge-hugging container.
var _top: MarginContainer
var _bottom_left: MarginContainer
var _bottom_right: MarginContainer
var _bar: HBoxContainer
var _status_flow: HFlowContainer
var _system_buttons: HBoxContainer
var _dock: HBoxContainer


func _ready() -> void:
	layer = HUD_LAYER
	_build()
	_arrange()
	get_viewport().size_changed.connect(_arrange)
	_refresh_all()
	EventBus.resources_changed.connect(_on_resources_changed)
	EventBus.city_level_changed.connect(_on_city_level_changed)
	EventBus.city_xp_changed.connect(_refresh_level.unbind(2))
	EventBus.game_loaded.connect(_refresh_all)
	EventBus.full_game_unlock_changed.connect(_refresh_level.unbind(1))


## Adds a button (icon over caption) to the dock and returns it. Buttons
## appear in the order added. [param variation] is the theme variation, see
## [ThemeBuilder].
func add_action_button(text: String, icon_name: String, on_pressed: Callable, variation: StringName = &"AccentButton") -> Button:
	var button: Button = UiKit.stacked_button(text, icon_name, variation, DOCK_BUTTON)
	button.pressed.connect(on_pressed)
	_dock.add_child(button)
	return button


## Adds a compact status widget (e.g. the family happiness chip) after the
## resources.
func add_status_control(control: Control) -> void:
	_status_flow.add_child(_chip_around(control))


## Hides the bottom corners while a panel covers their place.
func set_dock_visible(shown: bool) -> void:
	_bottom_right.visible = shown
	_bottom_left.visible = shown


## Y coordinate (logical units) of the bottom of the status row, so screens
## can place panels just below it.
func get_bottom_edge() -> float:
	return _top.get_global_rect().end.y


## Height (logical units) the dock covers at the bottom right, including
## its margin; 0 while hidden or empty.
func get_dock_height() -> float:
	if not _bottom_right.visible or _dock.get_child_count() == 0:
		return 0.0
	return _bottom_right.get_combined_minimum_size().y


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
	_top = _edge_container(Control.PRESET_TOP_WIDE)
	_bar = UiKit.row(CHIP_GAP)
	_top.add_child(_bar)
	_status_flow = HFlowContainer.new()
	_status_flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bar.add_child(_status_flow)
	_level = LevelBadge.new()
	_status_flow.add_child(_level)
	for definition: Dictionary in GameData.get_resource_definitions():
		_status_flow.add_child(_build_resource_chip(definition))
	_capped_chip = _chip_around(UiKit.label(CAPPED_TEXT, &"SmallStrong"))
	_capped_chip.tooltip_text = CAPPED_TOOLTIP
	_status_flow.add_child(_capped_chip)

	_system_buttons = UiKit.row(CHIP_GAP)
	_bar.add_child(_system_buttons)
	_system_buttons.add_child(SoundToggleButton.new())
	var menu_button: Button = UiKit.icon_button("menu", "Menu", &"Button")
	menu_button.pressed.connect(_on_menu_pressed)
	_system_buttons.add_child(menu_button)

	_bottom_left = _edge_container(Control.PRESET_BOTTOM_LEFT)
	_bottom_right = _edge_container(Control.PRESET_BOTTOM_RIGHT)
	_dock = UiKit.row(DOCK_GAP)
	_bottom_right.add_child(_dock)


func _build_resource_chip(definition: Dictionary) -> PanelContainer:
	var resource_id: String = String(definition.get("id", ""))
	var row: HBoxContainer = UiKit.row(CHIP_INNER_GAP)
	row.add_child(UiIcons.create_rect(resource_id, CHIP_ICON))
	var amount: Label = UiKit.label("0", &"Number")
	row.add_child(amount)
	_amount_labels[resource_id] = amount
	var chip: PanelContainer = _chip_around(row)
	chip.tooltip_text = String(definition.get("name", ""))
	return chip


## Wraps [param content] in a status chip.
func _chip_around(content: Control) -> PanelContainer:
	var chip: PanelContainer = PanelContainer.new()
	chip.theme_type_variation = &"ChipPanel"
	chip.custom_minimum_size.y = UiStyle.px(CHIP_HEIGHT)
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	content.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chip.add_child(content)
	return chip


## A container hugging the screen edge(s) of [param preset], growing inwards.
func _edge_container(preset: Control.LayoutPreset) -> MarginContainer:
	var container: MarginContainer = MarginContainer.new()
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(container)
	container.set_anchors_and_offsets_preset(preset)
	if preset != Control.PRESET_TOP_WIDE:
		container.grow_vertical = Control.GROW_DIRECTION_BEGIN
	if preset == Control.PRESET_BOTTOM_RIGHT:
		container.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	return container


## Keeps clear of notches and system bars; on upright phones the speaker
## and menu move to the bottom-left corner so the status row fits.
func _arrange() -> void:
	var insets: Dictionary = SafeArea.get_insets(get_viewport())
	for side: String in ["left", "right", "top", "bottom"]:
		var margin: int = UiStyle.pxi(UiStyle.SCREEN_MARGIN) + roundi(float(insets[side]))
		for container: MarginContainer in [_top, _bottom_left, _bottom_right]:
			container.add_theme_constant_override("margin_" + side, margin)
	_top.add_theme_constant_override("margin_bottom", UiStyle.pxi(UiStyle.TIGHT_GAP))
	var screen: Vector2 = _top.get_viewport_rect().size
	var cramped: bool = screen.y > screen.x and not UiScale.is_roomy()
	var home: Container = _bottom_left if cramped else _bar
	if _system_buttons.get_parent() != home:
		_system_buttons.reparent(home, false)
	_system_buttons.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var gap: int = UiStyle.pxi(TIGHT_CHIP_GAP if cramped else CHIP_GAP)
	_status_flow.add_theme_constant_override("h_separation", gap)
	_status_flow.add_theme_constant_override("v_separation", gap)


# --- Updating ----------------------------------------------------------------

func _refresh_all() -> void:
	for resource_id: Variant in _amount_labels:
		(_amount_labels[resource_id] as Label).text = format_amount(GameState.get_resource(String(resource_id)))
	_refresh_level()


func _refresh_level() -> void:
	var capped: bool = GameState.is_at_free_level_cap()
	_level.show_level(GameState.city_level, GameState.get_level_progress())
	_level.tooltip_text = CAPPED_TOOLTIP if capped else LEVEL_TEXT % GameState.city_level
	_capped_chip.visible = capped


func _on_resources_changed(resources: Dictionary) -> void:
	for resource_id: Variant in _amount_labels:
		var label: Label = _amount_labels[resource_id]
		var new_text: String = format_amount(int(resources.get(resource_id, 0)))
		if label.text != new_text:
			label.text = new_text
			_pulse(label)


func _on_city_level_changed(_new_level: int) -> void:
	_refresh_level()
	_pulse(_level)


func _on_menu_pressed() -> void:
	SaveManager.save_game()
	SceneRouter.go_to_main_menu()


## Briefly scales a control up and back to draw the eye to a change.
func _pulse(control: Control) -> void:
	control.pivot_offset = control.size / 2.0
	var tween: Tween = control.create_tween()
	tween.tween_property(control, "scale", Vector2.ONE * PULSE_SCALE, PULSE_SECONDS / 2.0)
	tween.tween_property(control, "scale", Vector2.ONE, PULSE_SECONDS / 2.0)
