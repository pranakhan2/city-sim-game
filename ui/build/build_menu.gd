## The build-mode panels along the bottom of the city screen.
##
## Three mutually exclusive views:
## - Catalogue: category tabs (from data/city.json) and a scrolling row of
##   building cards showing name, cost and lock state ("Level N").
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

## Size of one catalogue card (at least 48 px touch target either way).
const CARD_SIZE: Vector2 = Vector2(176, 132)

## Padding inside a card.
const CARD_PADDING: int = 10

## Font size of a card's building name.
const CARD_NAME_FONT_SIZE: int = 22

## Height reserved for the scrolling card row (cards + scrollbar).
const CARD_ROW_HEIGHT: float = 150.0

## Narrowest the text column of the placement / bulldoze bars may get;
## on narrow (portrait) screens the buttons wrap below instead of
## squeezing the text into a sliver.
const BAR_TEXT_MIN_WIDTH: float = 300.0

## Colour of "Level N" on locked cards.
const LOCK_TEXT_COLOUR: Color = Color(0.4, 0.4, 0.45)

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

var _sheet: BottomSheet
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
	_sheet = BottomSheet.new()
	add_child(_sheet)
	_catalogue = _build_catalogue()
	_placement_bar = _build_placement_bar()
	_bulldoze_bar = _build_bulldoze_bar()
	_sheet.add_panel(_catalogue, _get_catalogue_width)
	for bar: Control in [_placement_bar, _bulldoze_bar]:
		_sheet.add_panel(bar, func() -> float: return BottomSheet.BAR_MAX_WIDTH)
	hide_all()
	EventBus.resources_changed.connect(_on_progress_changed.unbind(1))
	EventBus.city_level_changed.connect(_on_progress_changed.unbind(1))


## Gives the menu its catalogue source. Call before showing it.
func setup(city_map: CityMap) -> void:
	_city_map = city_map
	_build_tabs()
	_sheet.refit()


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
	_cards_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rows.add_child(_cards_scroll)
	_cards_row = HBoxContainer.new()
	_cards_scroll.add_child(_cards_row)
	return panel


## Room for the tabs in one row and the fullest category's cards. The same
## for every tab, so the buttons never move when switching.
func _get_catalogue_width() -> float:
	if _city_map == null:
		return 0.0
	var most_cards: int = 1
	for category: Dictionary in _city_map.get_categories():
		most_cards = maxi(most_cards, _city_map.get_catalogue(String(category.get("id", ""))).size())
	var tabs_width: float = ThemeBuilder.PANEL_PADDING * 2.0
	for child: Control in _tab_header.get_children():
		tabs_width += child.get_combined_minimum_size().x + _tab_header.get_theme_constant("h_separation")
	return maxf(tabs_width, BottomSheet.width_for_cards(most_cards, CARD_SIZE.x))


func _build_tabs() -> void:
	var header: HFlowContainer = _tab_header
	for category: Dictionary in _city_map.get_categories():
		var category_id: String = String(category.get("id", ""))
		var tab: Button = Button.new()
		tab.text = String(category.get("label", category_id))
		tab.toggle_mode = true
		tab.button_group = _tab_group
		tab.pressed.connect(_select_category.bind(category_id))
		header.add_child(tab)
		_tab_buttons[category_id] = tab
	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	header.add_child(_button(BULLDOZE_TEXT, bulldoze_chosen.emit))
	header.add_child(_button(CLOSE_TEXT, close_requested.emit))


func _select_category(category_id: String) -> void:
	_current_category = category_id
	var tab: Button = _tab_buttons.get(category_id)
	if tab != null:
		tab.set_pressed_no_signal(true)
	_refresh_cards()
	_cards_scroll.scroll_horizontal = 0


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
	card.custom_minimum_size = CARD_SIZE
	card.tooltip_text = String(definition.get("name", building_id))
	var unlocked: bool = _city_map.is_unlocked(building_id)
	card.disabled = not unlocked or not Economy.can_afford(_city_map.get_cost(building_id))
	card.pressed.connect(building_chosen.emit.bind(building_id))

	var padding: MarginContainer = MarginContainer.new()
	padding.set_anchors_preset(Control.PRESET_FULL_RECT)
	padding.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "right", "top", "bottom"]:
		padding.add_theme_constant_override("margin_" + side, CARD_PADDING)
	card.add_child(padding)
	var column: VBoxContainer = VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	padding.add_child(column)

	var title: Label = Label.new()
	title.text = String(definition.get("name", building_id))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", CARD_NAME_FONT_SIZE)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
	row.add_child(LockIcon.new())
	var label: Label = Label.new()
	label.text = LEVEL_TEXT % level
	label.add_theme_font_size_override("font_size", CARD_NAME_FONT_SIZE)
	label.add_theme_color_override("font_color", LOCK_TEXT_COLOUR)
	label.add_theme_color_override("font_disabled_color", LOCK_TEXT_COLOUR)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(label)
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
