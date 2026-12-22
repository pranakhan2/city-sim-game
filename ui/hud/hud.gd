## The always-on-top heads-up display for the city view.
##
## Top bar: city level, a chip per resource, status widgets, sound and menu.
## Bottom-right dock: the screen's main actions (Build, Games).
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
## Gap between the HUD and the screen edges, and between its chips.
const SCREEN_MARGIN: int = 12
const CHIP_GAP: int = 6
## Icon sizes in the resource chips and the action dock.
const CHIP_ICON_POINTS: float = 22.0
const TOY_ICON_POINTS: float = 34.0
const DOCK_ICON_POINTS: int = 32
## Size of the action dock's buttons, per look.
const DOCK_BUTTON_SIZES: Dictionary = {
	UiStyle.Look.PAPER: Vector2(72, 62), UiStyle.Look.TOYBOX: Vector2(76, 76), UiStyle.Look.LANTERN: Vector2(66, 56),
}
## Height of every chip.
const CHIP_HEIGHT: float = 36.0
## How much a value "pops" when it changes, and for how long.
const PULSE_SCALE: float = 1.25
const PULSE_SECONDS: float = 0.25
const LEVEL_TEXT: String = "Level %d"
const CAPPED_TOOLTIP: String = "You've reached the highest free level. Your xp keeps counting, so unlocking the full game raises your level straight away."
## Button text -> [icon, theme variation, kind] for the action dock.
const ACTION_LOOKS: Dictionary = {
	"Build": ["build", &"AccentButton", "primary"],
	"Games": ["games", &"PlayButton", "play"],
}

## Resource id -> amount Label.
var _amount_labels: Dictionary = {}
var _level: LevelBadge
var _root: MarginContainer
## The status chips: level, resources, then whatever screens add.
var _status_row: HBoxContainer
var _system_buttons: HBoxContainer
var _bar: HBoxContainer
## Build / Games: within thumb reach at the bottom of the screen.
var _dock_root: MarginContainer
var _dock: Container
var _sound_corner: MarginContainer


func _ready() -> void:
	layer = HUD_LAYER
	_build()
	_apply_safe_area()
	get_viewport().size_changed.connect(_apply_safe_area)
	_refresh_all()
	EventBus.resources_changed.connect(_on_resources_changed)
	EventBus.city_level_changed.connect(_on_city_level_changed)
	EventBus.city_xp_changed.connect(func(_xp: int, _progress: float) -> void: _refresh_level())
	EventBus.game_loaded.connect(_refresh_all)
	EventBus.full_game_unlock_changed.connect(_refresh_level.unbind(1))


## Adds a button to the action dock and returns it. Lets other screens
## (city Build and Games, debug tools) share the HUD.
func add_action_button(text: String, on_pressed: Callable) -> Button:
	var action: Array = ACTION_LOOKS.get(text, ["sparkle", &"", "secondary"])
	var button: Button = Button.new()
	button.tooltip_text = text
	button.pressed.connect(on_pressed)
	button.theme_type_variation = &"GhostButton" if UiStyle.is_lantern() else action[1]
	button.custom_minimum_size = DOCK_BUTTON_SIZES[UiStyle.look]
	if UiStyle.is_toybox():
		for state: StringName in ThemeBuilder.BUTTON_STATES:
			var box: LayeredStyleBox = ThemeBuilder.button_box(action[2], state)
			for layer: StyleBoxFlat in box.layers:
				layer.set_corner_radius_all(int(button.custom_minimum_size.y / 2.0))
			button.add_theme_stylebox_override(state, box)
	var column: VBoxContainer = VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override(&"separation", 0)
	button.add_child(column)
	column.add_child(UiIcons.create_rect(action[0], DOCK_ICON_POINTS))
	var caption: Label = UiKit.label(text, &"Strong")
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_font_size_override(&"font_size", UiStyle.text_size("small"))
	if not UiStyle.is_lantern():
		caption.add_theme_color_override(&"font_color", ThemeBuilder.button_text_colour(action[2]))
	column.add_child(caption)
	if UiStyle.is_lantern() and _dock.get_child_count() > 0:
		var line: Control = UiKit.divider(true)
		line.custom_minimum_size.y = 38.0
		_dock.add_child(line)
	_dock.add_child(button)
	return button


## Adds a compact status widget (e.g. the family happiness chip) after the
## resources.
func add_status_control(control: Control) -> void:
	_status_row.add_child(_chip_around(control))


## Hides the action dock while a bottom panel covers its place.
func set_dock_visible(shown: bool) -> void:
	_dock_root.visible = shown
	_sound_corner.visible = shown and _is_portrait()


## Y coordinate (points) of the bottom of the HUD bar, so screens can
## place panels just below it.
func get_bottom_edge() -> float:
	return _bar.get_global_rect().end.y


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
	_root = _edge_container(Control.PRESET_TOP_WIDE)
	_bar = _row(CHIP_GAP)
	_root.add_child(_bar)
	_build_status()
	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.add_child(spacer)
	_system_buttons = _row(CHIP_GAP)
	_bar.add_child(_system_buttons)
	_system_buttons.add_child(SoundToggleButton.new())
	var menu_button: Button = UiKit.icon_button("menu", "Menu", &"Button")
	menu_button.pressed.connect(_on_menu_pressed)
	style_system_button(menu_button)
	_system_buttons.add_child(menu_button)

	_dock_root = _edge_container(Control.PRESET_BOTTOM_WIDE)
	_dock_root.grow_vertical = Control.GROW_DIRECTION_BEGIN
	if UiStyle.is_lantern():
		var glass: PanelContainer = PanelContainer.new()
		glass.add_theme_stylebox_override(&"panel", ThemeBuilder.panel_box("chip", Vector2(5, 4)))
		glass.size_flags_horizontal = Control.SIZE_SHRINK_END
		_dock_root.add_child(glass)
		_dock = _row(4)
		glass.add_child(_dock)
	else:
		_dock = _row(10)
		_dock.size_flags_horizontal = Control.SIZE_SHRINK_END
		_dock_root.add_child(_dock)
	_sound_corner = _edge_container(Control.PRESET_BOTTOM_WIDE)
	_sound_corner.grow_vertical = Control.GROW_DIRECTION_BEGIN


func _build_status() -> void:
	_level = LevelBadge.new()
	if not UiStyle.is_lantern():
		_bar.add_child(_level)
		_status_row = _row(CHIP_GAP if UiStyle.is_paper() else 16)
		_bar.add_child(_status_row)
	else:
		# One slim strip of glass, its parts told apart by hairlines.
		var strip: PanelContainer = PanelContainer.new()
		strip.add_theme_stylebox_override(&"panel", ThemeBuilder.panel_box("chip", Vector2(10, 3)))
		_bar.add_child(strip)
		_status_row = _row(9)
		strip.add_child(_status_row)
		_status_row.add_child(_level)
	if UiStyle.is_toybox():
		# Room for the first icon, which hangs over its pill's left end.
		var room: Control = Control.new()
		room.custom_minimum_size.x = 0.0
		_status_row.add_child(room)
	for definition: Dictionary in GameData.get_resource_definitions():
		var resource_id: String = String(definition.get("id", ""))
		var row: HBoxContainer = _row(5)
		row.tooltip_text = String(definition.get("name", ""))
		if not UiStyle.is_toybox():
			row.add_child(UiIcons.create_rect(resource_id, CHIP_ICON_POINTS))
		var amount: Label = UiKit.label("0", &"Number")
		amount.custom_minimum_size.y = CHIP_HEIGHT - 8.0
		row.add_child(amount)
		_amount_labels[resource_id] = amount
		_status_row.add_child(_chip_around(row, resource_id))


## Wraps [param content] in the look's chip.
func _chip_around(content: Control, hanging_icon: String = "") -> Control:
	content.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if UiStyle.is_lantern():
		var pair: HBoxContainer = _row(9)
		pair.add_child(UiKit.divider(true))
		pair.add_child(content)
		return pair
	var chip: PanelContainer = PanelContainer.new()
	chip.theme_type_variation = &"ChipPanel"
	chip.custom_minimum_size.y = CHIP_HEIGHT
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chip.add_child(content)
	if UiStyle.is_toybox() and not hanging_icon.is_empty():
		var box: StyleBox = ThemeBuilder.panel_box("chip", Vector2(12, 3))
		box.content_margin_left = TOY_ICON_POINTS * 0.62
		box.content_margin_bottom = 5
		chip.add_theme_stylebox_override(&"panel", box)
		var holder: Control = Control.new()
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_child(holder)
		var icon: TextureRect = UiIcons.create_rect(hanging_icon, TOY_ICON_POINTS)
		icon.position = Vector2(-TOY_ICON_POINTS * 1.14, -4.0)
		icon.size = Vector2.ONE * TOY_ICON_POINTS
		holder.add_child(icon)
	return chip


## The look of the small square buttons at the top right.
static func style_system_button(button: Button) -> void:
	for state: StringName in ThemeBuilder.BUTTON_STATES:
		var box: StyleBox = ThemeBuilder.panel_box("chip", Vector2(9, 9))
		if state in [&"pressed", &"hover_pressed"] and box is StyleBoxFlat:
			(box as StyleBoxFlat).bg_color = UiStyle.colour("surface_alt")
		button.add_theme_stylebox_override(state, box)


func _edge_container(preset: Control.LayoutPreset) -> MarginContainer:
	var container: MarginContainer = MarginContainer.new()
	container.set_anchors_and_offsets_preset(preset)
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "right", "top", "bottom"]:
		container.add_theme_constant_override("margin_" + side, SCREEN_MARGIN)
	add_child(container)
	return container


func _row(separation: int) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override(&"separation", separation)
	return row


func _is_portrait() -> bool:
	var screen: Vector2 = _root.get_viewport_rect().size
	return screen.y > screen.x


## Keeps clear of notches and system bars; on upright phones the
## speaker and menu move to the bottom-left corner so the top row fits.
func _apply_safe_area() -> void:
	var insets: Dictionary = SafeArea.get_insets(get_viewport())
	for side: String in ["left", "right", "top", "bottom"]:
		var margin: int = SCREEN_MARGIN + roundi(float(insets[side]))
		for container: MarginContainer in [_root, _dock_root, _sound_corner]:
			container.add_theme_constant_override("margin_" + side, margin)
	var portrait: bool = _is_portrait()
	var home: Node = _sound_corner if portrait else _bar
	if _system_buttons.get_parent() != home:
		_system_buttons.get_parent().remove_child(_system_buttons)
		home.add_child(_system_buttons)
	_system_buttons.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN if portrait else Control.SIZE_SHRINK_END
	_system_buttons.size_flags_vertical = Control.SIZE_SHRINK_END if portrait else Control.SIZE_SHRINK_CENTER
	for amount: Label in _amount_labels.values():
		amount.add_theme_font_size_override(&"font_size", UiStyle.text_size("number") - (2 if portrait else 0))
	if UiStyle.is_paper():
		_status_row.add_theme_constant_override(&"separation", 4 if portrait else CHIP_GAP)
		_bar.add_theme_constant_override(&"separation", 4 if portrait else CHIP_GAP)
	if UiStyle.is_toybox():
		_status_row.add_theme_constant_override(&"separation", 11 if _is_portrait() else 18)
		_bar.add_theme_constant_override(&"separation", 0 if _is_portrait() else 4)


# --- Updating ----------------------------------------------------------------

func _refresh_all() -> void:
	for resource_id: Variant in _amount_labels:
		(_amount_labels[resource_id] as Label).text = format_amount(GameState.get_resource(String(resource_id)))
	_refresh_level()


func _refresh_level() -> void:
	_level.show_level(GameState.city_level, GameState.get_level_progress())
	_level.tooltip_text = CAPPED_TOOLTIP if GameState.is_at_free_level_cap() else LEVEL_TEXT % GameState.city_level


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


## City level and progress: a star sticker (paper), a ring (toybox) or
## small lettering over a thin bar (lantern).
class LevelBadge:
	extends Control

	const SIZES: Dictionary = {
		UiStyle.Look.PAPER: Vector2(42, 42), UiStyle.Look.TOYBOX: Vector2(46, 46), UiStyle.Look.LANTERN: Vector2(46, 34),
	}
	var _level: int = 1
	var _progress: float = 0.0
	var _ring: RingMeter

	func _init() -> void:
		custom_minimum_size = SIZES[UiStyle.look]
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if UiStyle.is_toybox():
			_ring = RingMeter.new(SIZES[UiStyle.look].x)
			add_child(_ring)
			_ring.size = SIZES[UiStyle.look]

	func show_level(level: int, progress: float) -> void:
		_level = level
		_progress = progress
		if _ring != null:
			_ring.set_progress(progress, str(level))
		queue_redraw()

	func _draw() -> void:
		var number: Font = UiStyle.font("number")
		if UiStyle.is_paper():
			# A round ink-ringed token whose ring fills up with xp.
			var centre: Vector2 = size / 2.0
			var ink: Color = UiStyle.colour("ink")
			draw_circle(centre + Vector2(2, 2), 20.5, ink, true, -1.0, true)
			draw_circle(centre, 20.5, ink, true, -1.0, true)
			draw_circle(centre, 18.5, UiStyle.colour("track"), true, -1.0, true)
			if _progress > 0.0:
				draw_arc(centre, 16.2, -PI / 2.0, -PI / 2.0 + TAU * _progress, 40, UiStyle.colour("play"), 4.6, true)
			draw_circle(centre, 14.0, ink, true, -1.0, true)
			draw_circle(centre, 12.4, UiStyle.colour("primary"), true, -1.0, true)
			draw_string(number, centre + Vector2(-14, 6), str(_level), HORIZONTAL_ALIGNMENT_CENTER, 28, 17, ink)
		elif UiStyle.is_lantern():
			draw_string(UiStyle.font("overline"), Vector2(0, 19), "LV", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, UiStyle.colour("primary"))
			draw_string(number, Vector2(25, 21), str(_level), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, UiStyle.colour("ink"))
			draw_rect(Rect2(0, 27, size.x, 2.5), UiStyle.colour("track"))
			draw_rect(Rect2(0, 27, size.x * _progress, 2.5), UiStyle.colour("primary"))
