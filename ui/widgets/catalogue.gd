## A shop shelf: category tabs over a sideways-scrolling row of picture
## cards. The city's build menu and the home's furniture menu are both one.
##
## The owner fills it: [method setup] gives the tabs and a function making
## the cards of a category (use [method create_card]); [method add_tool]
## adds icon buttons at the right end of the tab row.
class_name Catalogue
extends PanelContainer

## Layout in points: card, picture, gap between cards, room under the
## cards for their shadow, gap between tabs, size of a phone's stacked tab.
const CARD_SIZE: Vector2 = Vector2(118.0, 118.0)
const TALL_CARD_SIZE: Vector2 = Vector2(118.0, 136.0)
## Between a boost's icon and number.
const BOOST_GAP: float = 2.0
const PICTURE_SIZE: Vector2 = Vector2(96.0, 66.0)
const CARD_GAP: float = 9.0
const SHADOW_ROOM: float = 4.0
const TAB_GAP: float = 2.0
const STACKED_TAB_WIDTH: float = 46.0
const STACKED_TAB_PADDING: Vector2 = Vector2(2.0, 4.0)
const LOCK_SIZE: float = 15.0
## Pictures of locked items are faded.
const LOCKED_TINT: Color = Color(1.0, 1.0, 1.0, 0.55)
const LEVEL_TEXT: String = "Level %d"

var _tab_header: HFlowContainer
var _tab_group: ButtonGroup = ButtonGroup.new()
## Category id -> its tab Button.
var _tabs: Dictionary = {}
var _scroll: ScrollContainer
var _cards_row: HBoxContainer
var _current_category: String = ""
## (category_id: String) -> Array of cards.
var _create_cards: Callable
## Cards in the fullest category.
var _most_cards: int = 1


func _init(card_height: float = CARD_SIZE.y) -> void:
	var rows: VBoxContainer = UiKit.column()
	add_child(rows)
	_tab_header = HFlowContainer.new()
	_tab_header.add_theme_constant_override(&"h_separation", UiStyle.pxi(TAB_GAP))
	rows.add_child(_tab_header)
	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size.y = UiStyle.px(card_height + SHADOW_ROOM)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rows.add_child(_scroll)
	_cards_row = UiKit.row(CARD_GAP)
	_scroll.add_child(_cards_row)


## Builds the tabs. [param categories]: {"id", "label"} each;
## [param icons]: category id -> icon name; [param create_cards]
## (category_id) -> Array[Button]; [param most_cards]: the longest shelf.
func setup(categories: Array[Dictionary], icons: Dictionary, create_cards: Callable, most_cards: int) -> void:
	_create_cards = create_cards
	_most_cards = maxi(most_cards, 1)
	for category: Dictionary in categories:
		var category_id: String = String(category.get("id", ""))
		var tab: Button = UiKit.button(String(category.get("label", category_id)), &"TabButton")
		tab.icon = UiIcons.get_icon(String(icons.get(category_id, "sparkle")))
		tab.tooltip_text = tab.text
		tab.toggle_mode = true
		tab.button_group = _tab_group
		tab.pressed.connect(select_category.bind(category_id))
		_tab_header.add_child(tab)
		_tabs[category_id] = tab
	_tab_header.add_child(UiKit.spacer())
	_stack_tabs_if_narrow()


## Adds an icon button to the right end of the tab row.
func add_tool(icon_name: String, tooltip: String, on_pressed: Callable) -> void:
	var tool: Button = UiKit.icon_button(icon_name, tooltip)
	tool.pressed.connect(on_pressed)
	_tab_header.add_child(tool)


## Shows the last used category (the first one the first time).
func open() -> void:
	if _current_category.is_empty() and not _tabs.is_empty():
		select_category(String(_tabs.keys()[0]))
	else:
		refresh()
	show()


## Switches to the tab of [param category_id].
func select_category(category_id: String) -> void:
	_current_category = category_id
	for tab_id: String in _tabs:
		(_tabs[tab_id] as Button).set_pressed_no_signal(tab_id == category_id)
	refresh()
	_scroll.scroll_horizontal = 0


## Makes the cards again (prices, money or level changed).
func refresh() -> void:
	for child: Node in _cards_row.get_children():
		_cards_row.remove_child(child)
		child.queue_free()
	for card: Button in _create_cards.call(_current_category):
		_cards_row.add_child(card)


## Room for the tabs in one row and the fullest category's cards, in
## logical units. The same for every tab, so nothing moves when switching.
func get_wanted_width() -> float:
	var tabs_width: float = UiStyle.px(UiStyle.PAD + UiStyle.BORDER) * 2.0
	for child: Control in _tab_header.get_children():
		tabs_width += child.get_combined_minimum_size().x + UiStyle.px(TAB_GAP)
	return maxf(tabs_width, BottomSheet.width_for_cards(_most_cards, CARD_SIZE.x, CARD_GAP))


## A card for one item: its picture, name, and price - or the level that
## unlocks it. [param boosts] (need id -> points) adds a line of need icons,
## spelled out in the tooltip by [param note] ("Energy +20").
static func create_card(item: Dictionary, picture: ModelThumb, cost: Dictionary, unlocked: bool, on_pressed: Callable, note: String = "", boosts: Dictionary = {}) -> Button:
	var item_name: String = String(item.get("name", item.get("id", "")))
	var card: Button = UiKit.button("", &"TileButton")
	card.name = String(item.get("id", "Card"))
	card.custom_minimum_size = UiStyle.size(CARD_SIZE if boosts.is_empty() else TALL_CARD_SIZE)
	card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	card.tooltip_text = item_name if note.is_empty() else "%s (%s)" % [item_name, note]
	card.disabled = not unlocked or not Economy.can_afford(cost)
	card.pressed.connect(on_pressed)
	var column: VBoxContainer = UiKit.column(1.0)
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, UiStyle.pxi(ThemeBuilder.TILE_PADDING.x))
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(column)
	if not unlocked:
		picture.modulate = LOCKED_TINT
	column.add_child(picture)
	column.add_child(_trimmed(item_name, &"SmallStrong"))
	if unlocked:
		var price: CostRow = CostRow.new()
		price.alignment = BoxContainer.ALIGNMENT_CENTER
		price.set_amounts(cost, true)
		column.add_child(price)
	else:
		column.add_child(_lock_row(int(item.get("unlock_level", 1))))
	if not boosts.is_empty():
		column.add_child(_boost_row(boosts))
	return card


static func _boost_row(boosts: Dictionary) -> HBoxContainer:
	var row: HBoxContainer = UiKit.row(BOOST_GAP)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	for need: String in boosts:
		if int(boosts[need]) > 0:
			row.add_child(UiIcons.create_rect(need, UiStyle.ICON_SMALL))
			row.add_child(UiKit.label("+%d" % int(boosts[need]), &"Caption"))
	return row


static func _trimmed(text: String, variation: StringName) -> Label:
	var label: Label = UiKit.ellipsis(text, variation)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


static func _lock_row(level: int) -> HBoxContainer:
	var row: HBoxContainer = UiKit.row(UiStyle.TIGHT_GAP)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(UiIcons.create_rect("lock", LOCK_SIZE))
	row.add_child(UiKit.label(LEVEL_TEXT % level, &"Caption"))
	return row


## On screens too narrow for icon-and-name tabs in one row, the name goes
## under the icon. Decided once: screens are rebuilt when the layout changes.
func _stack_tabs_if_narrow() -> void:
	if UiScale.is_roomy():
		return
	for tab: Button in _tabs.values():
		tab.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tab.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		tab.add_theme_font_size_override(&"font_size", UiStyle.pxi(UiStyle.SMALL))
		tab.add_theme_constant_override(&"icon_max_width", UiStyle.pxi(UiStyle.ICON))
		tab.add_theme_constant_override(&"h_separation", 0)
		tab.custom_minimum_size = Vector2(UiStyle.px(STACKED_TAB_WIDTH), UiStyle.touch())
		for state: StringName in ThemeBuilder.BUTTON_STATES:
			var box: StyleBoxFlat = ThemeBuilder.button_box(&"TabButton", state)
			ThemeBuilder.set_padding(box, STACKED_TAB_PADDING)
			tab.add_theme_stylebox_override(state, box)
