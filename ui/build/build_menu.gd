## The build-mode panels along the bottom of the city screen.
##
## Three mutually exclusive views:
## - Catalogue: category tabs (from data/city.json) and a scrolling row of
##   building cards showing picture, name, cost and lock state ("Level N").
##   Locked or unaffordable cards are disabled.
## - Placement bar: what is being placed, its cost, a hint/reason, and
##   Rotate / Cancel / Place buttons (touch players tap a cell, then Place).
## - Bulldoze bar: pick a building, then Move or Remove (shows the refund).
##
## It only displays and reports button presses through signals; the city's
## BuildController decides what happens. Reads the catalogue from [CityMap].
class_name BuildMenu
extends CanvasLayer

## A catalogue card was pressed.
signal building_chosen(building_id: String)
## The catalogue's Bulldoze button was pressed.
signal bulldoze_chosen
## The catalogue's Close button (or the bulldoze bar's Done) was pressed.
signal close_requested
## Placement bar buttons.
signal rotate_pressed
signal confirm_pressed
signal cancel_pressed
## Bulldoze bar buttons for the selected building.
signal move_pressed
signal remove_pressed
## Bulldoze bar's Back: deselect the building but stay in bulldoze mode.
signal deselect_pressed

## Above the HUD (10), below toasts.
const MENU_LAYER: int = 11

## Gap between panels and the screen edges.
const SCREEN_MARGIN: int = 10

## Caption size of the stacked phone tabs.
const TAB_CAPTION_SIZE: int = 11

## Widest the panels get.
const MAX_WIDTH: float = 700.0

## Size of one catalogue card and of the building picture on it.
const CARD_SIZE: Vector2 = Vector2(118, 126)
const THUMB_SIZE: Vector2 = Vector2(102, 66)

## Height reserved for the scrolling card row (cards + scrollbar).
const CARD_ROW_HEIGHT: float = 130.0

## Narrowest the text column of the placement / bulldoze bars may get.
const BAR_TEXT_MIN_WIDTH: float = 200.0

## Category id -> icon, and the look of a locked building's picture.
const CATEGORY_ICONS: Dictionary = {"road": "road", "home": "home", "shop": "shop", "fun": "park", "decor": "decor"}
const LOCKED_TINT: Color = Color(0.55, 0.55, 0.62, 0.55)

## Labels.
const BULLDOZE_TEXT: String = "Bulldoze"
const CLOSE_TEXT: String = "Close"
const ROTATE_TEXT: String = "Rotate"
const CANCEL_TEXT: String = "Cancel"
const PLACE_TEXT: String = "Place"
const MOVE_TEXT: String = "Move"
const REMOVE_TEXT: String = "Remove"
const DONE_TEXT: String = "Done"
const BACK_TEXT: String = "Back"
const LEVEL_TEXT: String = "Level %d"

var _city_map: CityMap
var _current_category: String = ""

var _catalogue: PanelContainer
var _tab_header: HFlowContainer
var _tab_group: ButtonGroup = ButtonGroup.new()
var _tab_buttons: Dictionary = {}
var _cards_row: HBoxContainer
var _cards_scroll: ScrollContainer

var _placement_bar: PanelContainer
var _placement_title: Label
var _placement_cost: CostRow
var _placement_hint: Label
var _rotate_button: Button
var _confirm_button: Button

var _bulldoze_bar: PanelContainer
var _bulldoze_title: Label
var _bulldoze_refund: CostRow
var _bulldoze_hint: Label
var _move_button: Button
var _remove_button: Button
var _bulldoze_back_button: Button


func _ready() -> void:
	layer = MENU_LAYER
	var root: MarginContainer = MarginContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	root.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "right", "top", "bottom"]:
		root.add_theme_constant_override("margin_" + side, SCREEN_MARGIN)
	add_child(root)
	var stack: VBoxContainer = VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(stack)
	_catalogue = _build_catalogue()
	_placement_bar = _build_placement_bar()
	_bulldoze_bar = _build_bulldoze_bar()
	for panel: Control in [_catalogue, _placement_bar, _bulldoze_bar]:
		stack.add_child(panel)
	hide_all()
	EventBus.resources_changed.connect(_on_progress_changed.unbind(1))
	EventBus.city_level_changed.connect(_on_progress_changed.unbind(1))


## Gives the menu its catalogue source. Call before showing it.
func setup(city_map: CityMap) -> void:
	_city_map = city_map
	_build_tabs()
	get_viewport().size_changed.connect(_fit_to_screen)
	_fit_to_screen()


## Panels stop growing at a comfortable reading width on tablets.
func _fit_to_screen() -> void:
	var width: float = minf(_catalogue.get_viewport_rect().size.x - SCREEN_MARGIN * 2.0, MAX_WIDTH)
	for panel: Control in [_catalogue, _placement_bar, _bulldoze_bar]:
		panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		panel.custom_minimum_size.x = width


## True while any build panel is visible.
func is_open() -> bool:
	return _catalogue.visible or _placement_bar.visible or _bulldoze_bar.visible


## Height in pixels the open panel covers at the bottom of the screen (0
## when none is open), so the city can keep the ghost or selection above it.
func get_covered_height() -> float:
	var top: float = INF
	for panel: Control in [_catalogue, _placement_bar, _bulldoze_bar]:
		if panel.visible:
			top = minf(top, panel.get_global_rect().position.y)
	if top == INF:
		return 0.0
	return maxf(0.0, _catalogue.get_viewport_rect().size.y - top)


## Hides every panel.
func hide_all() -> void:
	_catalogue.hide()
	_placement_bar.hide()
	_bulldoze_bar.hide()


## Shows the catalogue on the last used tab (the first tab the first time).
func show_catalogue() -> void:
	if not _catalogue.visible: AudioManager.play("panel_open")
	hide_all()
	if _current_category.is_empty() and not _city_map.get_categories().is_empty():
		_select_category(String(_city_map.get_categories()[0].get("id", "")))
	else:
		_refresh_cards()
	_catalogue.show()


## Shows the placement bar. [param cost] times [param multiplier] is shown
## (red where unaffordable); [param hint] explains validity or how to use it.
func show_placement(title: String, cost: Dictionary, multiplier: int, hint: String, can_confirm: bool, can_rotate: bool) -> void:
	hide_all()
	_placement_title.text = title
	_placement_cost.set_amounts(cost, true, multiplier)
	_placement_hint.text = hint
	_confirm_button.disabled = not can_confirm
	_rotate_button.visible = can_rotate
	_placement_bar.show()


## Shows the bulldoze bar. Without a selection only [param hint] and Done
## are shown; with one, the refund and Move / Remove / Back.
func show_bulldoze(title: String, hint: String, refund: Dictionary, has_selection: bool, can_remove: bool) -> void:
	hide_all()
	_bulldoze_title.text = title
	_bulldoze_title.visible = not title.is_empty()
	_bulldoze_hint.text = hint
	_bulldoze_refund.visible = has_selection and can_remove
	_bulldoze_refund.set_amounts(refund)
	_move_button.visible = has_selection
	_remove_button.visible = has_selection
	_remove_button.disabled = not can_remove
	_bulldoze_back_button.text = BACK_TEXT if has_selection else DONE_TEXT
	_bulldoze_bar.show()


# --- Catalogue -------------------------------------------------------------------

func _build_catalogue() -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	var rows: VBoxContainer = VBoxContainer.new()
	panel.add_child(rows)
	_tab_header = HFlowContainer.new()
	rows.add_child(_tab_header)
	_cards_scroll = ScrollContainer.new()
	_cards_scroll.custom_minimum_size.y = CARD_ROW_HEIGHT
	_cards_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_cards_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rows.add_child(_cards_scroll)
	_cards_row = HBoxContainer.new()
	# Leaves room for the cards' own shadows.
	_cards_row.add_theme_constant_override(&"separation", 9)
	_cards_scroll.add_child(_cards_row)
	return panel


func _build_tabs() -> void:
	var header: HFlowContainer = _tab_header
	header.add_theme_constant_override(&"h_separation", 2)
	for category: Dictionary in _city_map.get_categories():
		var category_id: String = String(category.get("id", ""))
		var tab: Button = Button.new()
		tab.theme_type_variation = &"TabButton"
		tab.icon = UiIcons.get_icon(CATEGORY_ICONS.get(category_id, "home"))
		tab.custom_minimum_size = Vector2.ONE * UiStyle.TOUCH
		tab.tooltip_text = String(category.get("label", category_id))
		tab.toggle_mode = true
		tab.button_group = _tab_group
		tab.pressed.connect(_select_category.bind(category_id))
		header.add_child(tab)
		_tab_buttons[category_id] = tab
	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	var bulldoze: Button = UiKit.icon_button("bulldoze", BULLDOZE_TEXT)
	bulldoze.pressed.connect(bulldoze_chosen.emit)
	header.add_child(bulldoze)
	var close_button: Button = UiKit.icon_button("close", CLOSE_TEXT)
	close_button.pressed.connect(close_requested.emit)
	header.add_child(close_button)


func _select_category(category_id: String) -> void:
	_current_category = category_id
	var tab: Button = _tab_buttons.get(category_id)
	if tab != null:
		tab.set_pressed_no_signal(true)
	_label_tabs()
	_refresh_cards()
	_cards_scroll.scroll_horizontal = 0


## Every tab shows its name on wide screens; on phones it sits under the icon.
func _label_tabs() -> void:
	var screen: Vector2 = _catalogue.get_viewport_rect().size
	for category_id: String in _tab_buttons:
		var tab: Button = _tab_buttons[category_id]
		tab.text = tab.tooltip_text
		if screen.x < screen.y:
			_stack_tab(tab)


## A phone tab: the icon over a small caption.
func _stack_tab(tab: Button) -> void:
	if tab.has_theme_font_size_override(&"font_size"):
		return
	tab.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tab.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	tab.add_theme_font_size_override(&"font_size", TAB_CAPTION_SIZE)
	tab.add_theme_constant_override(&"icon_max_width", 20)
	tab.add_theme_constant_override(&"h_separation", 0)
	tab.custom_minimum_size = Vector2(UiStyle.TOUCH, 48.0)
	for state: StringName in ThemeBuilder.BUTTON_STATES:
		var box: StyleBox = ThemeBuilder.button_box("tab", state)
		box.content_margin_left = 2.0
		box.content_margin_right = 2.0
		box.content_margin_top = 4.0
		box.content_margin_bottom = 3.0
		tab.add_theme_stylebox_override(state, box)


func _refresh_cards() -> void:
	for child: Node in _cards_row.get_children():
		_cards_row.remove_child(child)
		child.queue_free()
	for definition: Dictionary in _city_map.get_catalogue(_current_category):
		_cards_row.add_child(_build_card(definition))


func _build_card(definition: Dictionary) -> Button:
	var building_id: String = String(definition.get("id", ""))
	var card: Button = Button.new()
	card.name = building_id
	card.theme_type_variation = &"TileButton"
	card.custom_minimum_size = CARD_SIZE
	card.tooltip_text = String(definition.get("name", building_id))
	var unlocked: bool = _city_map.is_unlocked(building_id)
	var affordable: bool = Economy.can_afford(_city_map.get_cost(building_id))
	card.disabled = not unlocked or not affordable
	card.pressed.connect(building_chosen.emit.bind(building_id))

	var column: VBoxContainer = VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 7)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override(&"separation", 1)
	card.add_child(column)
	var thumb: BuildingThumb = BuildingThumb.new(definition, THUMB_SIZE)
	if not unlocked:
		thumb.modulate = LOCKED_TINT
	column.add_child(thumb)
	var title: Label = UiKit.label(String(definition.get("name", building_id)), &"Strong")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.add_theme_font_size_override(&"font_size", UiStyle.text_size("small"))
	if not unlocked:
		title.add_theme_color_override(&"font_color", UiStyle.colour("muted"))
	column.add_child(title)
	if unlocked:
		var cost: CostRow = CostRow.new()
		cost.alignment = BoxContainer.ALIGNMENT_CENTER
		cost.set_amounts(_city_map.get_cost(building_id), true)
		column.add_child(cost)
	else:
		column.add_child(_lock_row(_city_map.get_unlock_level(building_id)))
	return card


func _lock_row(level: int) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override(&"separation", 4)
	row.add_child(UiIcons.create_rect("lock", 15))
	row.add_child(UiKit.label(LEVEL_TEXT % level, &"Caption"))
	return row


func _on_progress_changed() -> void:
	if _catalogue.visible:
		_refresh_cards()


# --- Placement and bulldoze bars ------------------------------------------------------

func _build_placement_bar() -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	var layout: HFlowContainer = HFlowContainer.new()
	panel.add_child(layout)
	var info: VBoxContainer = VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.custom_minimum_size.x = BAR_TEXT_MIN_WIDTH
	info.add_theme_constant_override("separation", 2)
	layout.add_child(info)
	var title_row: HBoxContainer = HBoxContainer.new()
	info.add_child(title_row)
	_placement_title = Label.new()
	title_row.add_child(_placement_title)
	_placement_cost = CostRow.new()
	title_row.add_child(_placement_cost)
	_placement_hint = Label.new()
	_placement_hint.theme_type_variation = &"Caption"
	_placement_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(_placement_hint)
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.size_flags_horizontal = Control.SIZE_SHRINK_END
	layout.add_child(buttons)
	_rotate_button = _button(ROTATE_TEXT, rotate_pressed.emit)
	buttons.add_child(_rotate_button)
	buttons.add_child(_button(CANCEL_TEXT, cancel_pressed.emit))
	_confirm_button = _button(PLACE_TEXT, confirm_pressed.emit)
	_confirm_button.theme_type_variation = &"AccentButton"
	buttons.add_child(_confirm_button)
	return panel


func _build_bulldoze_bar() -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	var layout: HFlowContainer = HFlowContainer.new()
	panel.add_child(layout)
	var info: VBoxContainer = VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.custom_minimum_size.x = BAR_TEXT_MIN_WIDTH
	info.add_theme_constant_override("separation", 2)
	layout.add_child(info)
	var title_row: HBoxContainer = HBoxContainer.new()
	info.add_child(title_row)
	_bulldoze_title = Label.new()
	title_row.add_child(_bulldoze_title)
	_bulldoze_refund = CostRow.new()
	title_row.add_child(_bulldoze_refund)
	_bulldoze_hint = Label.new()
	_bulldoze_hint.theme_type_variation = &"Caption"
	_bulldoze_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(_bulldoze_hint)
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.size_flags_horizontal = Control.SIZE_SHRINK_END
	layout.add_child(buttons)
	_move_button = _button(MOVE_TEXT, move_pressed.emit)
	buttons.add_child(_move_button)
	_remove_button = _button(REMOVE_TEXT, remove_pressed.emit)
	_remove_button.theme_type_variation = &"AccentButton"
	buttons.add_child(_remove_button)
	_bulldoze_back_button = _button(DONE_TEXT, _on_bulldoze_back_pressed)
	buttons.add_child(_bulldoze_back_button)
	return panel


func _on_bulldoze_back_pressed() -> void:
	if _move_button.visible:
		deselect_pressed.emit()
	else:
		close_requested.emit()


func _button(text: String, on_pressed: Callable) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.pressed.connect(on_pressed)
	return button
