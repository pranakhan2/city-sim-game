## The decorating panels along the bottom of the home interior.
##
## Three mutually exclusive views (the same model as the city's [BuildMenu]):
## - Catalogue: category tabs (data/furniture.json) and a scrolling row of
##   item cards with name, cost (or "Level N" when locked) and what it
##   boosts ("Energy +20"). Locked or unaffordable cards are disabled.
## - Placement bar: the item, its cost, the change it would make to the
##   home's comfort ("Energy +12, Comfort +2"), a hint, and Rotate /
##   Cancel / Place (touch: tap a cell, then Place or tap the ghost again).
## - Selection bar: a placed item, its sell refund, Move / Rotate / Sell / Done.
##
## Display only: it reports presses through signals and [HomeDecorator]
## decides what happens. Item data comes from [HomeStore].
class_name FurnitureMenu
extends CanvasLayer

## A catalogue card was pressed.
signal item_chosen(item_id: String)
## Close (catalogue) or Done (selection bar) was pressed.
signal close_requested
## Placement bar buttons.
signal rotate_pressed
signal confirm_pressed
signal cancel_pressed
## Selection bar buttons.
signal move_pressed
signal turn_pressed
signal sell_pressed

## Same layer as the city's build menu (above the HUD, below toasts).
const MENU_LAYER: int = 11

## Catalogue card size (touch friendly) and inner padding.
const CARD_SIZE: Vector2 = Vector2(196, 150)
const CARD_PADDING: int = 8
const CARD_NAME_FONT_SIZE: int = 22
const CARD_BOOST_FONT_SIZE: int = 18
const CARD_ROW_HEIGHT: float = 168.0

## Narrowest the text column of a bar may get before the buttons wrap below.
const BAR_TEXT_MIN_WIDTH: float = 300.0

## Text colours: locked level, comfort gains and losses.
const LOCK_TEXT_COLOUR: Color = Color(0.4, 0.4, 0.45)
const GAIN_COLOUR: Color = Color(0.2, 0.55, 0.25)
const LOSS_COLOUR: Color = Color(0.8, 0.3, 0.2)
const BOOST_COLOUR: Color = Color(0.3, 0.42, 0.55)

## Labels.
const CLOSE_TEXT: String = "Close"
const ROTATE_TEXT: String = "Rotate"
const CANCEL_TEXT: String = "Cancel"
const PLACE_TEXT: String = "Buy"
const PLACE_MOVE_TEXT: String = "Place"
const MOVE_TEXT: String = "Move"
const SELL_TEXT: String = "Sell"
const DONE_TEXT: String = "Done"
const LEVEL_TEXT: String = "Level %d"
const BOOST_ENTRY: String = "%s +%d"
const DELTA_ENTRY: String = "%s %+d"
const NO_CHANGE_TEXT: String = "Home comfort won't change (already at the cap)."
const DELTA_PREFIX: String = "Home: "

## Need id -> display name (from data/needs.json).
var _need_names: Dictionary = {}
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
var _placement_delta: Label
var _placement_hint: Label
var _confirm_button: Button

var _selection_bar: PanelContainer
var _selection_title: Label
var _selection_refund: CostRow
var _selection_delta: Label
var _selection_hint: Label


func _ready() -> void:
	layer = MENU_LAYER
	_sheet = BottomSheet.new()
	add_child(_sheet)
	_catalogue = _build_catalogue()
	_placement_bar = _build_placement_bar()
	_selection_bar = _build_selection_bar()
	_sheet.add_panel(_catalogue, _get_catalogue_width)
	for bar: Control in [_placement_bar, _selection_bar]:
		_sheet.add_panel(bar, func() -> float: return BottomSheet.BAR_MAX_WIDTH)
	hide_all()
	EventBus.resources_changed.connect(_on_progress_changed.unbind(1))
	EventBus.city_level_changed.connect(_on_progress_changed.unbind(1))


## Gives the menu the need names for "Energy +20" texts and builds the tabs.
func setup(need_names: Dictionary) -> void:
	_need_names = need_names
	_build_tabs()
	_sheet.refit()


## True while any panel is visible.
func is_open() -> bool:
	return _catalogue.visible or _placement_bar.visible or _selection_bar.visible


## Hides every panel.
func hide_all() -> void:
	_catalogue.hide()
	_placement_bar.hide()
	_selection_bar.hide()


## Height in pixels the open panel covers at the bottom of the screen (0
## when none is open), so the camera can keep the ghost above it.
func get_covered_height() -> float:
	var top: float = INF
	for panel: Control in [_catalogue, _placement_bar, _selection_bar]:
		if panel.visible:
			top = minf(top, panel.get_global_rect().position.y)
	if top == INF:
		return 0.0
	return maxf(0.0, _catalogue.get_viewport_rect().size.y - top)


## Shows the catalogue on the last used tab (the first tab the first time).
func show_catalogue() -> void:
	if not _catalogue.visible: AudioManager.play("panel_open")
	hide_all()
	var categories: Array[Dictionary] = HomeStore.get_categories()
	if _current_category.is_empty() and not categories.is_empty():
		_select_category(String(categories[0].get("id", "")))
	else:
		_refresh_cards()
	_catalogue.show()


## Shows the placement bar. [param delta] is the comfort change (need ->
## points) placing it would make; [param moving] means no cost (a move).
func show_placement(title: String, cost: Dictionary, delta: Dictionary, hint: String, can_confirm: bool, moving: bool) -> void:
	hide_all()
	_placement_title.text = title
	_placement_cost.visible = not moving
	_placement_cost.set_amounts(cost, true)
	_set_delta_label(_placement_delta, delta, not moving)
	_placement_hint.text = hint
	_confirm_button.disabled = not can_confirm
	_confirm_button.text = PLACE_MOVE_TEXT if moving else PLACE_TEXT
	_placement_bar.show()


## Shows the selection bar for a placed item: its sell [param refund] and
## the comfort lost if it were sold ([param delta]).
func show_selection(title: String, refund: Dictionary, delta: Dictionary, hint: String) -> void:
	hide_all()
	_selection_title.text = title
	_selection_refund.set_amounts(refund)
	_set_delta_label(_selection_delta, delta, true)
	_selection_hint.text = hint
	_selection_bar.show()


## "Energy +20, Comfort +3" for a definition's boosts (data order of needs).
func describe_boosts(boosts: Dictionary) -> String:
	var parts: PackedStringArray = []
	for need: Variant in _need_names:
		if int(boosts.get(need, 0)) > 0:
			parts.append(BOOST_ENTRY % [String(_need_names[need]), int(boosts[need])])
	return ", ".join(parts)


# --- Catalogue -----------------------------------------------------------------------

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
	var most_cards: int = 1
	for category: Dictionary in HomeStore.get_categories():
		most_cards = maxi(most_cards, HomeStore.get_catalogue(String(category.get("id", ""))).size())
	var tabs_width: float = ThemeBuilder.PANEL_PADDING * 2.0
	for child: Control in _tab_header.get_children():
		tabs_width += child.get_combined_minimum_size().x + _tab_header.get_theme_constant("h_separation")
	return maxf(tabs_width, BottomSheet.width_for_cards(most_cards, CARD_SIZE.x))


func _build_tabs() -> void:
	for category: Dictionary in HomeStore.get_categories():
		var category_id: String = String(category.get("id", ""))
		var tab: Button = Button.new()
		tab.text = String(category.get("label", category_id))
		tab.toggle_mode = true
		tab.button_group = _tab_group
		tab.pressed.connect(_select_category.bind(category_id))
		_tab_header.add_child(tab)
		_tab_buttons[category_id] = tab
	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_header.add_child(spacer)
	_tab_header.add_child(_button(CLOSE_TEXT, close_requested.emit))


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
	for definition: Dictionary in HomeStore.get_catalogue(_current_category):
		_cards_row.add_child(_build_card(definition))


func _build_card(definition: Dictionary) -> Button:
	var item_id: String = String(definition.get("id", ""))
	var card: Button = Button.new()
	card.name = item_id
	card.custom_minimum_size = CARD_SIZE
	card.tooltip_text = String(definition.get("name", item_id))
	var unlocked: bool = HomeStore.is_unlocked(item_id)
	var cost: Dictionary = definition.get("cost", {})
	card.disabled = not unlocked or not Economy.can_afford(cost)
	card.pressed.connect(item_chosen.emit.bind(item_id))

	var padding: MarginContainer = MarginContainer.new()
	padding.set_anchors_preset(Control.PRESET_FULL_RECT)
	padding.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "right", "top", "bottom"]:
		padding.add_theme_constant_override("margin_" + side, CARD_PADDING)
	card.add_child(padding)
	var column: VBoxContainer = VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 4)
	padding.add_child(column)
	column.add_child(_card_label(String(definition.get("name", item_id)), CARD_NAME_FONT_SIZE, Color(0, 0, 0, 0)))
	if unlocked:
		var price: CostRow = CostRow.new()
		price.alignment = BoxContainer.ALIGNMENT_CENTER
		price.set_amounts(cost, true)
		column.add_child(price)
	else:
		column.add_child(_lock_row(int(definition.get("unlock_level", 1))))
	column.add_child(_card_label(describe_boosts(definition.get("boosts", {})), CARD_BOOST_FONT_SIZE, BOOST_COLOUR))
	return card


func _card_label(text: String, font_size: int, colour: Color) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	if colour.a > 0.0:
		label.add_theme_color_override("font_color", colour)
		label.add_theme_color_override("font_disabled_color", colour)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _lock_row(level: int) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(LockIcon.new())
	var label: Label = _card_label(LEVEL_TEXT % level, CARD_NAME_FONT_SIZE, LOCK_TEXT_COLOUR)
	# A wrapping label inside an HBox has no minimum width and would be
	# squeezed to one letter per line; "Level 4" is short, so never wrap it.
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	row.add_child(label)
	return row


func _on_progress_changed() -> void:
	if _catalogue.visible:
		_refresh_cards()


# --- Bars ----------------------------------------------------------------------------

func _build_placement_bar() -> PanelContainer:
	var parts: Dictionary = _build_bar()
	_placement_title = parts["title"]
	_placement_cost = parts["amounts"]
	_placement_delta = parts["delta"]
	_placement_hint = parts["hint"]
	var buttons: HBoxContainer = parts["buttons"]
	buttons.add_child(_button(ROTATE_TEXT, rotate_pressed.emit))
	buttons.add_child(_button(CANCEL_TEXT, cancel_pressed.emit))
	_confirm_button = _button(PLACE_TEXT, confirm_pressed.emit)
	_confirm_button.theme_type_variation = &"AccentButton"
	buttons.add_child(_confirm_button)
	return parts["panel"]


func _build_selection_bar() -> PanelContainer:
	var parts: Dictionary = _build_bar()
	_selection_title = parts["title"]
	_selection_refund = parts["amounts"]
	_selection_delta = parts["delta"]
	_selection_hint = parts["hint"]
	var buttons: HBoxContainer = parts["buttons"]
	buttons.add_child(_button(MOVE_TEXT, move_pressed.emit))
	buttons.add_child(_button(ROTATE_TEXT, turn_pressed.emit))
	var sell: Button = _button(SELL_TEXT, sell_pressed.emit)
	sell.theme_type_variation = &"AccentButton"
	buttons.add_child(sell)
	buttons.add_child(_button(DONE_TEXT, close_requested.emit))
	return parts["panel"]


## A bar: title + amounts, a comfort-change line, a hint, and a button row
## that wraps under the text on narrow screens.
func _build_bar() -> Dictionary:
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
	var title: Label = Label.new()
	title_row.add_child(title)
	var amounts: CostRow = CostRow.new()
	title_row.add_child(amounts)
	var delta: Label = Label.new()
	delta.theme_type_variation = &"Caption"
	delta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(delta)
	var hint: Label = Label.new()
	hint.theme_type_variation = &"Caption"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(hint)
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.size_flags_horizontal = Control.SIZE_SHRINK_END
	layout.add_child(buttons)
	return {"panel": panel, "title": title, "amounts": amounts, "delta": delta, "hint": hint, "buttons": buttons}


## "Home: Energy +12, Comfort +2" in green (red for losses).
func _set_delta_label(label: Label, delta: Dictionary, shown: bool) -> void:
	label.visible = shown
	if not shown:
		return
	if delta.is_empty():
		label.text = NO_CHANGE_TEXT
		label.add_theme_color_override("font_color", LOCK_TEXT_COLOUR)
		return
	var parts: PackedStringArray = []
	var any_gain: bool = false
	for need: Variant in _need_names:
		if delta.has(need):
			parts.append(DELTA_ENTRY % [String(_need_names[need]), int(delta[need])])
			any_gain = any_gain or int(delta[need]) > 0
	label.text = DELTA_PREFIX + ", ".join(parts)
	label.add_theme_color_override("font_color", GAIN_COLOUR if any_gain else LOSS_COLOUR)


func _button(text: String, on_pressed: Callable) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.pressed.connect(on_pressed)
	return button
